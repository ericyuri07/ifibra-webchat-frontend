import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';
import '../core/plataforma/plataforma.dart' as plataforma;
import 'player_audio.dart';
import 'tema.dart';
import 'texto_formatado.dart';

String hora(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Linha de sistema ("Eric iniciou o atendimento.")
class LinhaSistema extends StatelessWidget {
  final String texto;
  const LinhaSistema(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
          child: Text(texto, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
        ),
      ),
    );
  }
}

class Balao extends StatelessWidget {
  final Mensagem m;
  final bool mesmoAutorAnterior;
  final VoidCallback? onTentarDeNovo;
  const Balao({super.key, required this.m, this.mesmoAutorAnterior = false, this.onTentarDeNovo});

  @override
  Widget build(BuildContext context) {
    if (m.autor == Autor.sistema) return LinhaSistema(m.texto ?? '');
    final cs = Theme.of(context).colorScheme;
    final meu = m.autor == Autor.cliente;
    final fundo = meu ? Cores.marca : cs.surface;
    final cor = meu ? Colors.white : cs.onSurface;
    final raio = Radius.circular(18);
    final quem = m.autor == Autor.bot ? 'Assistente iFibra' : (m.nome ?? 'Atendente');

    return Padding(
      padding: EdgeInsets.only(top: mesmoAutorAnterior ? 2 : 10, left: meu ? 48 : 12, right: meu ? 12 : 48),
      child: Column(
        crossAxisAlignment: meu ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (!meu && !mesmoAutorAnterior)
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 3),
              child: Text(quem, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: fundo,
                borderRadius: BorderRadius.only(
                  topLeft: raio,
                  topRight: raio,
                  bottomLeft: meu ? raio : const Radius.circular(4),
                  bottomRight: meu ? const Radius.circular(4) : raio,
                ),
                border: meu ? null : Border.all(color: cs.outlineVariant),
                boxShadow: const [BoxShadow(color: Color(0x0A141414), blurRadius: 4, offset: Offset(0, 2))],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  if (m.arquivo != null) ...[
                    _Anexo(m: m, cor: cor),
                    if (m.texto != null) const SizedBox(height: 6),
                  ],
                  if (m.texto != null && m.texto!.isNotEmpty)
                    TextoFormatado(m.texto!, estilo: TextStyle(color: cor, fontSize: 15, height: 1.35), corLink: cor),
                ]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 3, left: 6, right: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(hora(m.data), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              if (meu) ...[const SizedBox(width: 4), _estado(context)],
            ]),
          ),
        ],
      ),
    );
  }

  Widget _estado(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    switch (m.estado) {
      case EstadoEnvio.enviando:
        return Icon(Icons.schedule, size: 13, color: cs.onSurfaceVariant);
      case EstadoEnvio.enviado:
        return Icon(Icons.check, size: 14, color: cs.onSurfaceVariant);
      case EstadoEnvio.falhou:
        return InkWell(
          onTap: onTentarDeNovo,
          child: const Text('Falhou · tentar de novo',
              style: TextStyle(fontSize: 11.5, color: Cores.perigo, fontWeight: FontWeight.w600)),
        );
    }
  }
}

class _Anexo extends StatelessWidget {
  final Mensagem m;
  final Color cor;
  const _Anexo({required this.m, required this.cor});

  @override
  Widget build(BuildContext context) {
    final a = m.arquivo!;
    final temUrl = a.url.isNotEmpty;
    switch (a.midia) {
      case TipoMidia.audio:
        return PlayerAudio(
          // iPhone (app ou Safari) não toca OGG/WebM: já começa pela versão MP3
          url: !temUrl ? null : (plataforma.ehIOS && a.urlMp3 != null ? a.urlMp3 : a.url),
          urlAlternativa: a.urlMp3,
          bytes: m.bytesLocais == null ? null : Uint8List.fromList(m.bytesLocais!),
          tipo: a.tipo,
          cor: cor,
          key: ValueKey('${m.id}-${plataforma.ehIOS}'),
        );
      case TipoMidia.imagem:
        final img = m.bytesLocais != null
            ? Image.memory(Uint8List.fromList(m.bytesLocais!), fit: BoxFit.cover)
            : Image.network(a.url,
                fit: BoxFit.cover,
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                errorBuilder: (_, _, _) => _Cartao(a: a, cor: cor, icone: Icons.image_outlined));
        return GestureDetector(
          onTap: temUrl ? () => launchUrl(Uri.parse(a.url), mode: LaunchMode.externalApplication) : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 280, maxWidth: 280), child: img),
          ),
        );
      case TipoMidia.video:
        return _Cartao(a: a, cor: cor, icone: Icons.play_circle_outline);
      case TipoMidia.arquivo:
        return _Cartao(a: a, cor: cor, icone: Icons.description_outlined);
    }
  }
}

class _Cartao extends StatelessWidget {
  final Arquivo a;
  final Color cor;
  final IconData icone;
  const _Cartao({required this.a, required this.cor, required this.icone});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: a.url.isEmpty ? null : () => launchUrl(Uri.parse(a.url), mode: LaunchMode.externalApplication),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(border: Border.all(color: cor.withValues(alpha: 0.3)), borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icone, color: cor, size: 22),
          const SizedBox(width: 8),
          Flexible(child: Text(a.nome, overflow: TextOverflow.ellipsis, style: TextStyle(color: cor, fontWeight: FontWeight.w500))),
        ]),
      ),
    );
  }
}
