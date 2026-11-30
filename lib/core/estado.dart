import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import 'models.dart';

/// Estado da conversa guardado no aparelho (localStorage na web): sobrevive a recarregar a página
/// e a fechar o app. Expira depois de [AppConfig.validadeSessao] parado.
class EstadoChat {
  String? atendimentoId;
  StatusAtendimento? status;
  String? cursor;
  String? atendenteNome;
  List<Mensagem> historico;
  bool som;
  bool notifOferecido;

  /// Token do link personalizado (WhatsApp -> chat).
  String? token;
  String? nomeCliente;

  /// Chave que o back-end devolve na 1ª conversa: mantém o mesmo contato no Opa nas próximas.
  String? chaveCliente;

  EstadoChat({
    this.atendimentoId,
    this.status,
    this.cursor,
    this.atendenteNome,
    List<Mensagem>? historico,
    this.som = true,
    this.notifOferecido = false,
    this.token,
    this.nomeCliente,
    this.chaveCliente,
  }) : historico = historico ?? [];

  /// Começa uma conversa nova mantendo o que é do cliente (som, token, nome, chave).
  EstadoChat novaConversa() => EstadoChat(
        som: som,
        notifOferecido: notifOferecido,
        token: token,
        nomeCliente: nomeCliente,
        chaveCliente: chaveCliente,
      );

  Map<String, dynamic> toJson() => {
        'atendimentoId': atendimentoId,
        'status': status?.name,
        'cursor': cursor,
        'atendenteNome': atendenteNome,
        'historico': historico.where((m) => m.estado == EstadoEnvio.enviado).map((m) => m.toJson()).toList(),
        'som': som,
        'notifOferecido': notifOferecido,
        'token': token,
        'nomeCliente': nomeCliente,
        'chaveCliente': chaveCliente,
        'atualizadoEm': DateTime.now().millisecondsSinceEpoch,
      };

  static EstadoChat fromJson(Map<String, dynamic> j) {
    final atualizado = DateTime.fromMillisecondsSinceEpoch((j['atualizadoEm'] as num?)?.toInt() ?? 0);
    final vencido = DateTime.now().difference(atualizado) > AppConfig.validadeSessao;
    final e = EstadoChat(
      som: j['som'] as bool? ?? true,
      notifOferecido: j['notifOferecido'] as bool? ?? false,
      token: j['token'] as String?,
      nomeCliente: j['nomeCliente'] as String?,
      chaveCliente: j['chaveCliente'] as String?,
    );
    if (vencido) return e; // conversa velha: começa outra, mas o cliente continua o mesmo
    e
      ..atendimentoId = j['atendimentoId'] as String?
      ..status = j['status'] == null ? null : statusDe(j['status'] as String?)
      ..cursor = j['cursor'] as String?
      ..atendenteNome = j['atendenteNome'] as String?
      ..historico = (j['historico'] as List? ?? [])
          .whereType<Map>()
          .map((m) => Mensagem.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    return e;
  }
}

class EstadoRepo {
  static const _chave = 'ifibra_chat_v3';

  Future<EstadoChat> carregar() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_chave);
      if (s == null) return EstadoChat();
      return EstadoChat.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
    } catch (_) {
      return EstadoChat();
    }
  }

  Future<void> salvar(EstadoChat e) async {
    try {
      final p = await SharedPreferences.getInstance();
      final h = e.historico;
      if (h.length > 300) e.historico = h.sublist(h.length - 300);
      await p.setString(_chave, jsonEncode(e.toJson()));
    } catch (_) {}
  }

  Future<String?> lerTexto(String chave) async {
    try {
      return (await SharedPreferences.getInstance()).getString(chave);
    } catch (_) {
      return null;
    }
  }

  Future<void> gravarTexto(String chave, String valor) async {
    try {
      await (await SharedPreferences.getInstance()).setString(chave, valor);
    } catch (_) {}
  }
}
