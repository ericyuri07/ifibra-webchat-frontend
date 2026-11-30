import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Texto com *negrito* (estilo WhatsApp) e links clicáveis.
class TextoFormatado extends StatefulWidget {
  final String texto;
  final TextStyle? estilo;
  final Color? corLink;
  const TextoFormatado(this.texto, {super.key, this.estilo, this.corLink});

  @override
  State<TextoFormatado> createState() => _TextoFormatadoState();
}

class _TextoFormatadoState extends State<TextoFormatado> {
  final _toques = <TapGestureRecognizer>[];
  static final _padrao = RegExp(r'(https?://[^\s<]+)|\*([^*\n]+)\*');

  @override
  void dispose() {
    for (final t in _toques) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final t in _toques) {
      t.dispose();
    }
    _toques.clear();
    final spans = <InlineSpan>[];
    var i = 0;
    for (final m in _padrao.allMatches(widget.texto)) {
      if (m.start > i) spans.add(TextSpan(text: widget.texto.substring(i, m.start)));
      final url = m.group(1);
      if (url != null) {
        final t = TapGestureRecognizer()
          ..onTap = () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        _toques.add(t);
        spans.add(TextSpan(
          text: url,
          recognizer: t,
          style: TextStyle(decoration: TextDecoration.underline, color: widget.corLink),
        ));
      } else {
        spans.add(TextSpan(text: m.group(2), style: const TextStyle(fontWeight: FontWeight.w700)));
      }
      i = m.end;
    }
    if (i < widget.texto.length) spans.add(TextSpan(text: widget.texto.substring(i)));
    return SelectableText.rich(TextSpan(style: widget.estilo, children: spans));
  }
}
