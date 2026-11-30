import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../config.dart';
import '../push/push.dart' as push;
import 'api.dart';
import 'estado.dart';
import 'models.dart';
import 'plataforma/plataforma.dart' as plataforma;

const _uuid = Uuid();

/// Anexo escolhido e ainda não enviado.
class Anexo {
  final Uint8List bytes;
  final String nome;
  final String tipo;
  const Anexo(this.bytes, this.nome, this.tipo);
}

enum CartaoNotificacao { nenhum, oferecer, instalarIOS, ativado, recusado }

/// Toda a lógica do chat (sem interface): abre o atendimento, envia, consulta mensagens novas,
/// grava áudio, encerra e começa conversa nova. A tela só observa este objeto.
class ChatController extends ChangeNotifier {
  final ChatApi api;
  final EstadoRepo repo;
  ChatController({ChatApi? api, EstadoRepo? repo})
      : api = api ?? ChatApi(),
        repo = repo ?? EstadoRepo();

  EstadoChat _e = EstadoChat();
  final List<Mensagem> mensagens = [];
  List<Opcao> opcoes = const [];
  List<Aviso> avisos = const [];
  String avisosFechados = '';
  bool carregando = true;
  bool semConexao = false;
  CartaoNotificacao cartao = CartaoNotificacao.nenhum;
  int naoLidas = 0;
  Anexo? anexo;
  String? erro;

  Timer? _poll;
  Timer? _avisosTimer;
  int _falhas = 0;
  bool _consultando = false;
  Future<String>? _iniciando;
  bool _visivel = true;
  bool _descartado = false;

  StatusAtendimento get status => _e.status ?? StatusAtendimento.bot;
  String? get atendenteNome => _e.atendenteNome;
  bool get encerrado => _e.atendimentoId != null && status == StatusAtendimento.encerrado;
  bool get som => _e.som;
  bool get temAtendimento => _e.atendimentoId != null;

  /* ------------------------------ Início ------------------------------ */

  Future<void> iniciar() async {
    _e = await repo.carregar();
    avisosFechados = await repo.lerTexto('ifibra_avisos_fechados') ?? '';

    // Link personalizado: ?t=<token>. Fica salvo e sai da barra de endereço.
    final params = plataforma.parametrosUrl();
    final tokenUrl = params['t'];
    final assunto = params['assunto'];
    if (tokenUrl != null && tokenUrl.isNotEmpty && tokenUrl != _e.token) {
      _e = _e.novaConversa()
        ..token = tokenUrl.length > 40 ? tokenUrl.substring(0, 40) : tokenUrl
        ..nomeCliente = null;
    }
    if (tokenUrl != null || assunto != null) plataforma.limparParametrosUrl();

    await push.iniciarPush();

    if (_e.atendimentoId != null) {
      await _restaurar(voltou: true);
    } else if (_e.token != null && await _retomarPeloLink()) {
      // restaurado pelo link
    } else {
      _mostrarBoasVindas();
    }
    carregando = false;
    notifyListeners();
    _atualizarAvisos();
    if (assunto != null && assunto.trim().isNotEmpty) {
      enviarTexto(assunto.trim().length > 200 ? assunto.trim().substring(0, 200) : assunto.trim());
    }
  }

  Future<void> _restaurar({required bool voltou}) async {
    mensagens
      ..clear()
      ..addAll(_e.historico);
    if (mensagens.isEmpty) {
      // aparelho perdeu o histórico local: busca no back-end
      try {
        final h = await api.historico(_e.atendimentoId!);
        _e.historico = h.mensagens;
        mensagens.addAll(h.mensagens);
        _e.cursor = h.cursor;
        _e.status = h.status;
        _e.atendenteNome = h.atendente?.nome ?? _e.atendenteNome;
      } on ApiException catch (err) {
        if (err.status == 404) {
          _e = _e.novaConversa();
          _mostrarBoasVindas();
          await _salvar();
          return;
        }
      } catch (_) {}
    }
    if (encerrado) {
      _iniciarPolling();
      return;
    }
    if (voltou && mensagens.isNotEmpty) {
      mensagens.add(Mensagem(id: _uuid.v4(), autor: Autor.sistema, texto: 'Que bom te ver de volta! Seu atendimento continua de onde parou.'));
    }
    _iniciarPolling();
    if (push.permissaoPush() == 'granted') _registrarPush();
  }

  Future<bool> _retomarPeloLink() async {
    try {
      final s = await api.retomarSessao(_e.token!);
      if (s == null) {
        _e.token = null; // link vencido: conversa nova
        return false;
      }
      _e.nomeCliente = s.nomeCliente ?? _e.nomeCliente;
      if (s.atendimentoId != null && s.status != StatusAtendimento.encerrado) {
        _e
          ..atendimentoId = s.atendimentoId
          ..status = s.status
          ..cursor = s.cursor
          ..atendenteNome = s.atendente?.nome
          ..historico = s.mensagens;
        await _salvar();
        await _restaurar(voltou: true);
        return true;
      }
    } catch (err) {
      debugPrint('[chat] retomar sessão: $err');
    }
    return false;
  }

  void _mostrarBoasVindas() {
    var texto = AppConfig.mensagemBoasVindas;
    final nome = _e.nomeCliente?.trim();
    if (nome != null && nome.isNotEmpty) texto = texto.replaceFirst(RegExp(r'^Olá!'), 'Olá, ${nome.split(' ').first}!');
    mensagens
      ..clear()
      ..add(Mensagem(id: 'boas-vindas', autor: Autor.bot, texto: texto));
    opcoes = const [];
  }

  /* ------------------------------ Atendimento ------------------------------ */

  Future<String> _garantirAtendimento() {
    if (_e.atendimentoId != null && !encerrado) return Future.value(_e.atendimentoId!);
    return _iniciando ??= () async {
      try {
        final r = await api.iniciarAtendimento(
          origem: plataforma.enderecoAtual() ?? 'app',
          token: _e.token,
          chaveCliente: _e.chaveCliente,
        );
        final boasVindas = mensagens.where((m) => m.id == 'boas-vindas').toList();
        _e = _e.novaConversa()
          ..atendimentoId = r.id
          ..status = r.status
          ..cursor = r.cursor
          ..chaveCliente = r.chaveCliente ?? _e.chaveCliente
          ..historico = boasVindas;
        await _salvar();
        _iniciarPolling();
        if (push.permissaoPush() == 'granted') _registrarPush();
        return r.id;
      } finally {
        _iniciando = null;
      }
    }();
  }

  void _iniciarPolling() {
    _poll?.cancel();
    _consultar();
  }

  void _agendar() {
    if (_descartado) return;
    _poll?.cancel();
    final Duration espera;
    if (_falhas > 0) {
      espera = Duration(milliseconds: (2000 * (1 << _falhas.clamp(0, 4))).clamp(2000, 30000));
    } else if (encerrado) {
      // encerrado: continua olhando devagar, porque o Opa pode voltar a escrever (ex.: pesquisa de satisfação)
      espera = AppConfig.intervaloPollingEncerrado;
    } else {
      espera = AppConfig.intervaloPolling;
    }
    _poll = Timer(espera, _consultar);
  }

  Future<void> _consultar() async {
    final id = _e.atendimentoId;
    if (id == null || _consultando || _descartado) return;
    _consultando = true;
    try {
      final r = await api.buscarAtualizacoes(id, _e.cursor, status: _e.status);
      if (_e.atendimentoId != id) return; // conversa trocou no meio
      _falhas = 0;
      semConexao = false;
      if (r.cursor != null) _e.cursor = r.cursor;
      var novas = 0;
      for (final m in r.mensagens) {
        final i = mensagens.indexWhere((x) => x.id == m.id);
        if (i >= 0) {
          mensagens[i] = m; // eco da própria mensagem (ex.: anexo com o link definitivo)
          _trocarNoHistorico(m);
          continue;
        }
        mensagens.add(m);
        _e.historico.add(m);
        if (m.autor != Autor.cliente) {
          novas++;
          opcoes = m.opcoes;
          _avisarMensagem(m);
        }
      }
      final antes = _e.status;
      _e.status = r.status;
      if (r.atendente != null) _e.atendenteNome = r.atendente!.nome;
      if (antes != StatusAtendimento.encerrado && r.status == StatusAtendimento.encerrado) opcoes = const [];
      if (novas > 0 || antes != r.status) await _salvar();
      notifyListeners();
    } on ApiException catch (err) {
      if (err.status == 404) {
        _e.status = StatusAtendimento.encerrado;
        await _salvar();
        notifyListeners();
        _poll?.cancel();
        return; // atendimento sumiu do back-end: só resta começar outro
      }
      _falhou();
    } catch (_) {
      _falhou();
    } finally {
      _consultando = false;
    }
    if (_e.atendimentoId == id) _agendar();
  }

  void _falhou() {
    _falhas++;
    if (_falhas >= 2 && !semConexao) {
      semConexao = true;
      notifyListeners();
    }
  }

  void _trocarNoHistorico(Mensagem m) {
    final i = _e.historico.indexWhere((x) => x.id == m.id);
    if (i >= 0) {
      _e.historico[i] = m;
    } else {
      _e.historico.add(m);
    }
  }

  /* ------------------------------ Envio ------------------------------ */

  Future<void> enviarTexto(String texto, {String? opcaoId}) => _enviar(texto: texto, opcaoId: opcaoId);

  /// Envia o texto digitado junto com o anexo escolhido (se houver).
  Future<void> enviarComposicao(String texto) {
    final a = anexo;
    anexo = null;
    return _enviar(texto: texto, anexo: a);
  }

  Future<void> _enviar({String? texto, String? opcaoId, Anexo? anexo, Mensagem? repetir}) async {
    texto = texto?.trim();
    if ((texto == null || texto.isEmpty) && anexo == null) return;
    if (encerrado) return;
    opcoes = const [];
    final local = repetir ??
        Mensagem(
          id: _uuid.v4(),
          autor: Autor.cliente,
          texto: texto == null || texto.isEmpty ? null : texto,
          arquivo: anexo == null ? null : Arquivo(url: '', nome: anexo.nome, tipo: anexo.tipo),
          bytesLocais: anexo?.bytes,
          estado: EstadoEnvio.enviando,
        );
    local.estado = EstadoEnvio.enviando;
    if (repetir == null) mensagens.add(local);
    notifyListeners();
    try {
      final id = await _garantirAtendimento();
      final conf = local.bytesLocais != null
          ? await api.enviarArquivo(id,
              bytes: local.bytesLocais!,
              nome: local.arquivo!.nome,
              tipo: local.arquivo!.tipo,
              texto: local.texto,
              idLocal: local.id)
          : await api.enviarTexto(id, texto: local.texto!, opcaoId: opcaoId, idLocal: local.id);
      final i = mensagens.indexWhere((m) => m.id == local.id);
      if (i >= 0) mensagens[i] = conf;
      _trocarNoHistorico(conf);
      await _salvar();
      _talvezOferecerNotificacao();
    } catch (err) {
      debugPrint('[chat] enviar: $err');
      local.estado = EstadoEnvio.falhou;
      if (err is ApiException && err.status == 409) {
        _e.status = StatusAtendimento.encerrado;
      }
      if (err is ApiException && err.status == 413) {
        erro = 'O arquivo é grande demais (máximo ${AppConfig.maxArquivoMB} MB).';
      }
    }
    notifyListeners();
  }

  void tentarDeNovo(Mensagem m) {
    if (m.estado != EstadoEnvio.falhou) return;
    _enviar(repetir: m);
  }

  void escolherAnexo(Anexo a) {
    if (a.bytes.length > AppConfig.maxArquivoMB * 1024 * 1024) {
      erro = 'O arquivo passa de ${AppConfig.maxArquivoMB} MB.';
    } else {
      anexo = a;
    }
    notifyListeners();
  }

  void limparAnexo() {
    anexo = null;
    notifyListeners();
  }

  void limparErro() => erro = null;

  /* ------------------------------ Gravação de áudio ------------------------------ */

  AudioRecorder? _gravador;
  DateTime? inicioGravacao;
  Timer? _limiteGravacao;
  String _tipoGravacao = 'audio/mp4';
  bool get gravando => inicioGravacao != null;

  Future<void> iniciarGravacao() async {
    if (gravando || encerrado) return;
    final g = _gravador ??= AudioRecorder();
    try {
      if (!await g.hasPermission()) {
        erro = 'Não foi possível usar o microfone. Libere a permissão nas configurações.';
        notifyListeners();
        return;
      }
      // Chrome/Firefox/Android web: Opus em WebM (já conferido com o Opa). Safari e app: AAC em MP4.
      var encoder = AudioEncoder.aacLc;
      var ext = 'm4a';
      _tipoGravacao = 'audio/mp4';
      if (plataforma.ehWeb && await g.isEncoderSupported(AudioEncoder.opus)) {
        encoder = AudioEncoder.opus;
        ext = 'webm';
        _tipoGravacao = 'audio/webm';
      }
      await g.start(RecordConfig(encoder: encoder, numChannels: 1), path: await plataforma.caminhoGravacao(ext));
      inicioGravacao = DateTime.now();
      _limiteGravacao = Timer(AppConfig.maxGravacao, () => pararGravacao(enviar: true));
    } catch (err) {
      debugPrint('[chat] gravar: $err');
      erro = 'Não foi possível gravar o áudio neste aparelho.';
    }
    notifyListeners();
  }

  Future<void> pararGravacao({required bool enviar}) async {
    final g = _gravador;
    final inicio = inicioGravacao;
    if (g == null || inicio == null) return;
    _limiteGravacao?.cancel();
    inicioGravacao = null;
    notifyListeners();
    try {
      if (!enviar) {
        await g.cancel();
        return;
      }
      final caminho = await g.stop();
      if (caminho == null || DateTime.now().difference(inicio) < const Duration(seconds: 1)) return;
      final bytes = await plataforma.lerGravacao(caminho);
      if (bytes.isEmpty) return;
      final ext = _tipoGravacao == 'audio/webm' ? 'webm' : 'm4a';
      await _enviar(anexo: Anexo(bytes, 'audio-${DateTime.now().millisecondsSinceEpoch}.$ext', _tipoGravacao));
    } catch (err) {
      debugPrint('[chat] parar gravação: $err');
    }
  }

  /* ------------------------------ Encerrar / nova conversa ------------------------------ */

  Future<void> encerrar() async {
    final id = _e.atendimentoId;
    if (id == null) return reiniciar();
    try {
      await api.encerrar(id);
    } catch (err) {
      debugPrint('[chat] encerrar: $err');
    }
    _e.status = StatusAtendimento.encerrado;
    opcoes = const [];
    await _salvar();
    notifyListeners();
  }

  Future<void> reiniciar() async {
    _poll?.cancel();
    if (gravando) await pararGravacao(enviar: false);
    _e = _e.novaConversa();
    anexo = null;
    semConexao = false;
    _falhas = 0;
    _mostrarBoasVindas();
    await _salvar();
    notifyListeners();
  }

  /* ------------------------------ Avisos de mensagem nova ------------------------------ */

  set visivel(bool v) {
    if (_visivel == v) return;
    _visivel = v;
    if (v && naoLidas > 0) {
      naoLidas = 0;
      notifyListeners();
    }
    plataforma.atualizarTituloPagina(_tituloPagina);
  }

  String get _tituloPagina => '${naoLidas > 0 ? '($naoLidas) ' : ''}Atendimento · iFibra';

  void _avisarMensagem(Mensagem m) {
    if (_visivel) return;
    naoLidas++;
    plataforma.atualizarTituloPagina(_tituloPagina);
    if (_e.som) push.bipe();
    final titulo = m.autor == Autor.atendente ? '${m.nome ?? 'Atendente'} respondeu' : 'iFibra respondeu';
    final corpo = m.texto ?? (m.arquivo != null ? '📎 Enviou um arquivo' : 'Nova mensagem');
    push.notificarLocal(titulo, corpo.length > 140 ? corpo.substring(0, 140) : corpo);
  }

  void alternarSom() {
    _e.som = !_e.som;
    _salvar();
    notifyListeners();
  }

  void _talvezOferecerNotificacao() {
    if (_e.notifOferecido) return;
    _e.notifOferecido = true;
    _salvar();
    if (push.precisaInstalarNoIOS()) {
      cartao = CartaoNotificacao.instalarIOS;
    } else if (push.permissaoPush() == 'default') {
      cartao = CartaoNotificacao.oferecer;
    } else if (push.permissaoPush() == 'granted') {
      _registrarPush();
    }
    notifyListeners();
  }

  bool get podeInstalarApp => push.podeInstalar();

  /// Mostra "Ativar avisos" no menu enquanto o cliente ainda não respondeu à permissão.
  bool get podeAtivarAvisos => push.precisaInstalarNoIOS() || push.permissaoPush() == 'default';

  /// Pelo menu: no iPhone fora da Tela de Início explica como instalar; nos outros pede a permissão.
  void oferecerAvisos() {
    if (push.precisaInstalarNoIOS()) {
      cartao = CartaoNotificacao.instalarIOS;
      notifyListeners();
    } else {
      ativarNotificacoes();
    }
  }

  Future<void> instalarApp() async {
    await push.instalarApp();
    notifyListeners();
  }

  Future<void> ativarNotificacoes() async {
    final p = await push.pedirPermissaoPush();
    cartao = p == 'granted' ? CartaoNotificacao.ativado : CartaoNotificacao.recusado;
    notifyListeners();
    if (p == 'granted') _registrarPush();
    Timer(const Duration(seconds: 4), fecharCartao);
  }

  void fecharCartao() {
    if (cartao == CartaoNotificacao.nenhum) return;
    cartao = CartaoNotificacao.nenhum;
    if (!_descartado) notifyListeners();
  }

  Future<void> _registrarPush() async {
    final id = _e.atendimentoId;
    if (id == null) return;
    try {
      await push.registrarPush(api, id);
    } catch (err) {
      debugPrint('[chat] push: $err');
    }
  }

  /* ------------------------------ Avisos de rede (massiva / manutenção) ------------------------------ */

  Future<void> _atualizarAvisos() async {
    try {
      avisos = (await api.buscarAvisos()).where((a) => a.regiao.isNotEmpty).toList();
      notifyListeners();
    } catch (_) {}
    _avisosTimer?.cancel();
    if (!_descartado) _avisosTimer = Timer(AppConfig.intervaloAvisos, _atualizarAvisos);
  }

  String get _assinaturaAvisos => (avisos.map((a) => a.id).toList()..sort()).join('|');

  List<Aviso> get avisosVisiveis => avisos.isEmpty || avisosFechados == _assinaturaAvisos ? const [] : avisos;

  void fecharAvisos() {
    avisosFechados = _assinaturaAvisos;
    repo.gravarTexto('ifibra_avisos_fechados', avisosFechados);
    notifyListeners();
  }

  /* ------------------------------ ------------------------------ */

  Future<void> _salvar() => repo.salvar(_e);

  @override
  void dispose() {
    _descartado = true;
    _poll?.cancel();
    _avisosTimer?.cancel();
    _limiteGravacao?.cancel();
    _gravador?.dispose();
    super.dispose();
  }
}
