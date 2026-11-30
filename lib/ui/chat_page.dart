import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../core/chat_controller.dart';
import '../core/models.dart';
import '../core/plataforma/plataforma.dart' as plataforma;
import 'avisos.dart';
import 'balao.dart';
import 'compositor.dart';
import 'tema.dart';

class ChatPage extends StatefulWidget {
  final ChatController c;
  const ChatPage({super.key, required this.c});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with WidgetsBindingObserver {
  final _scroll = ScrollController();
  StreamSubscription<bool>? _vis;
  int _qtd = 0;

  ChatController get c => widget.c;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _vis = plataforma.mudouVisibilidade.listen((v) => c.visivel = v);
    c.addListener(_mudou);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) => c.visivel = s == AppLifecycleState.resumed;

  void _mudou() {
    if (c.erro != null) {
      final e = c.erro!;
      c.limparErro();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e)));
    }
    final n = c.mensagens.length + c.opcoes.length + (c.cartao == CartaoNotificacao.nenhum ? 0 : 1);
    if (n != _qtd) {
      final perto = !_scroll.hasClients || _scroll.position.maxScrollExtent - _scroll.offset < 160;
      final minha = c.mensagens.isNotEmpty && c.mensagens.last.autor == Autor.cliente;
      _qtd = n;
      if (perto || minha) _rolarParaFim();
    }
  }

  void _rolarParaFim() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vis?.cancel();
    c.removeListener(_mudou);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _confirmarEncerrar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Encerrar atendimento?'),
        content: const Text('Você pode começar uma nova conversa quando quiser.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Encerrar')),
        ],
      ),
    );
    if (ok == true) c.encerrar();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final largo = MediaQuery.sizeOf(context).width >= 980;
        final chat = _chat(context);
        if (!largo) return Scaffold(body: chat);
        return Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const SizedBox(width: 300, child: PainelLateral()),
                  const SizedBox(width: 24),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: DecoratedBox(
                        decoration: BoxDecoration(border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
                        child: chat,
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _chat(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (c.carregando) return const Center(child: CircularProgressIndicator());
    return Column(children: [
      _Cabecalho(c: c, onEncerrar: _confirmarEncerrar),
      if (c.semConexao)
        Container(
          width: double.infinity,
          color: const Color(0xFFFFF4E5),
          padding: const EdgeInsets.all(6),
          child: const Text('Reconectando…', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8A5300), fontSize: 13)),
        ),
      if (c.avisosVisiveis.isNotEmpty) AvisosRede(avisos: c.avisosVisiveis, onFechar: c.fecharAvisos),
      Expanded(
        child: ColoredBox(
          color: cs.surfaceContainerLowest,
          child: SelectionArea(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 12, top: 4),
              children: [
                for (var i = 0; i < c.mensagens.length; i++)
                  Balao(
                    key: ValueKey(c.mensagens[i].id),
                    m: c.mensagens[i],
                    mesmoAutorAnterior: i > 0 &&
                        c.mensagens[i - 1].autor == c.mensagens[i].autor &&
                        c.mensagens[i - 1].nome == c.mensagens[i].nome,
                    onTentarDeNovo: () => c.tentarDeNovo(c.mensagens[i]),
                  ),
                if (c.cartao != CartaoNotificacao.nenhum) _CartaoNotificacao(c: c),
                if (c.opcoes.isNotEmpty || c.encerrado) _OpcoesRapidas(c: c),
              ],
            ),
          ),
        ),
      ),
      Compositor(c: c),
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: InkWell(
          onTap: () => launchUrl(Uri.parse(AppConfig.privacidadeUrl)),
          child: Text('Ao conversar, você concorda com nossa Política de Privacidade.',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
        ),
      ),
    ]);
  }
}

class _Cabecalho extends StatelessWidget {
  final ChatController c;
  final VoidCallback onEncerrar;
  const _Cabecalho({required this.c, required this.onEncerrar});

  String get _status => switch (c.status) {
        StatusAtendimento.bot => 'Online · respondemos em instantes',
        StatusAtendimento.fila => 'Aguardando um atendente…',
        StatusAtendimento.atendimento => c.atendenteNome != null ? '${c.atendenteNome} está te atendendo' : 'Em atendimento',
        StatusAtendimento.encerrado => c.temAtendimento ? 'Atendimento encerrado' : 'Online · respondemos em instantes',
      };

  @override
  Widget build(BuildContext context) {
    final atendente = c.status == StatusAtendimento.atendimento && c.atendenteNome != null && c.atendenteNome!.isNotEmpty;
    final online = !c.encerrado;
    return Material(
      color: Cores.tinta,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
          child: Row(children: [
            Stack(children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Cores.marca,
                child: Text(atendente ? c.atendenteNome![0].toUpperCase() : 'iF',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: online ? Cores.ok : Colors.grey,
                    shape: BoxShape.circle,
                    border: Border.all(color: Cores.tinta, width: 2),
                  ),
                ),
              ),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text(AppConfig.titulo, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                Text(_status, style: const TextStyle(color: Color(0xFFBDB9B2), fontSize: 12.5), overflow: TextOverflow.ellipsis),
              ]),
            ),
            PopupMenuButton<String>(
              tooltip: 'Mais opções',
              icon: const Icon(Icons.more_vert, color: Colors.white),
              onSelected: (v) {
                switch (v) {
                  case 'som':
                    c.alternarSom();
                  case 'encerrar':
                    onEncerrar();
                  case 'nova':
                    c.reiniciar();
                  case 'instalar':
                    c.instalarApp();
                  case 'avisos':
                    c.oferecerAvisos();
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'som', child: Text(c.som ? 'Desativar sons' : 'Ativar sons')),
                if (c.podeAtivarAvisos) const PopupMenuItem(value: 'avisos', child: Text('Ativar notificações')),
                if (c.podeInstalarApp) const PopupMenuItem(value: 'instalar', child: Text('Instalar app')),
                if (c.temAtendimento && !c.encerrado) const PopupMenuItem(value: 'encerrar', child: Text('Encerrar atendimento')),
                if (c.encerrado) const PopupMenuItem(value: 'nova', child: Text('Iniciar nova conversa')),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}

class _OpcoesRapidas extends StatelessWidget {
  final ChatController c;
  const _OpcoesRapidas({required this.c});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 8,
        children: c.encerrado
            ? [
                FilledButton.icon(
                  onPressed: c.reiniciar,
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: const Text('Iniciar nova conversa'),
                ),
              ]
            : [
                for (final o in c.opcoes)
                  OutlinedButton(
                    onPressed: () => c.enviarTexto(o.label, opcaoId: o.id),
                    style: OutlinedButton.styleFrom(foregroundColor: Cores.marca, side: const BorderSide(color: Cores.marca)),
                    child: Text(o.label),
                  ),
              ],
      ),
    );
  }
}

class _CartaoNotificacao extends StatelessWidget {
  final ChatController c;
  const _CartaoNotificacao({required this.c});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (titulo, texto) = switch (c.cartao) {
      CartaoNotificacao.instalarIOS => (
          'Quer ser avisado quando responderem?',
          'No iPhone, toque em Compartilhar e depois em "Adicionar à Tela de Início". O chat vira um app e te avisa das respostas.'
        ),
      CartaoNotificacao.ativado => ('Avisos ativados ✓', 'Vamos te avisar quando a iFibra responder.'),
      CartaoNotificacao.recusado => ('Tudo bem!', 'Se mudar de ideia, é só liberar as notificações nas configurações.'),
      _ => ('Quer ser avisado quando responderem?', 'Assim você pode fechar o chat sem perder nada.'),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Card(
        elevation: 0,
        color: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: cs.outlineVariant)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('🔔', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(texto, style: TextStyle(color: cs.onSurfaceVariant)),
                if (c.cartao == CartaoNotificacao.oferecer || c.cartao == CartaoNotificacao.instalarIOS)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      if (c.cartao == CartaoNotificacao.oferecer)
                        FilledButton(onPressed: c.ativarNotificacoes, child: const Text('Ativar avisos')),
                      if (c.podeInstalarApp) OutlinedButton(onPressed: c.instalarApp, child: const Text('Instalar app')),
                      TextButton(
                        onPressed: c.fecharCartao,
                        child: Text(c.cartao == CartaoNotificacao.instalarIOS ? 'Entendi' : 'Agora não'),
                      ),
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Painel lateral nas telas largas (computador): contatos e atalhos.
class PainelLateral extends StatelessWidget {
  const PainelLateral({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget item(IconData i, String t, String? url) => ListTile(
          leading: Icon(i, color: Cores.marca),
          title: Text(t),
          onTap: url == null || url.isEmpty ? null : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Text('iFibra', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Cores.marca)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Text('Fale com a gente. A assistente virtual responde na hora e, se precisar, chama um atendente.',
            style: TextStyle(color: cs.onSurfaceVariant)),
      ),
      if (AppConfig.whatsappUrl.isNotEmpty) item(Icons.chat_outlined, 'WhatsApp', AppConfig.whatsappUrl),
      if (AppConfig.telefone.isNotEmpty) item(Icons.call_outlined, AppConfig.telefone, 'tel:${AppConfig.telefone.replaceAll(RegExp(r'\D'), '')}'),
      item(Icons.public, 'Voltar ao site', AppConfig.siteUrl),
    ]);
  }
}
