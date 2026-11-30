import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/chat_controller.dart';
import 'tema.dart';

const _extensoes = ['jpg', 'jpeg', 'png', 'gif', 'webp', 'pdf', 'doc', 'docx', 'xls', 'xlsx', 'txt', 'mp3', 'ogg', 'm4a', 'wav', 'mp4', 'mov'];

String tipoPorExtensao(String nome) {
  final ext = nome.contains('.') ? nome.split('.').last.toLowerCase() : '';
  return const {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'gif': 'image/gif',
        'webp': 'image/webp',
        'pdf': 'application/pdf',
        'doc': 'application/msword',
        'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'xls': 'application/vnd.ms-excel',
        'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'txt': 'text/plain',
        'mp3': 'audio/mpeg',
        'ogg': 'audio/ogg',
        'm4a': 'audio/mp4',
        'wav': 'audio/wav',
        'mp4': 'video/mp4',
        'mov': 'video/quicktime',
      }[ext] ??
      'application/octet-stream';
}

/// Campo de digitação + anexar + gravar áudio + enviar.
class Compositor extends StatefulWidget {
  final ChatController c;
  const Compositor({super.key, required this.c});

  @override
  State<Compositor> createState() => _CompositorState();
}

class _CompositorState extends State<Compositor> {
  final _texto = TextEditingController();
  final _foco = FocusNode();
  Timer? _relogio;

  ChatController get c => widget.c;

  @override
  void initState() {
    super.initState();
    _texto.addListener(() => setState(() {}));
    _foco.onKeyEvent = (node, e) {
      // Enter envia; Shift+Enter quebra linha
      if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.enter && !HardwareKeyboard.instance.isShiftPressed) {
        _enviar();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    };
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _enviar() {
    if (c.gravando) {
      c.pararGravacao(enviar: true);
      return;
    }
    final t = _texto.text.trim();
    if (t.isEmpty && c.anexo == null) return;
    c.enviarComposicao(t);
    _texto.clear();
    _foco.requestFocus();
  }

  Future<void> _anexar() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: _extensoes);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    c.escolherAnexo(Anexo(bytes, f.name, tipoPorExtensao(f.name)));
    _foco.requestFocus();
  }

  Future<void> _gravar() async {
    await c.iniciarGravacao();
    _relogio?.cancel();
    if (c.gravando) _relogio = Timer.periodic(const Duration(milliseconds: 250), (_) => mounted ? setState(() {}) : null);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bloqueado = c.encerrado;
    final vazio = _texto.text.trim().isEmpty && c.anexo == null;
    if (!c.gravando) _relogio?.cancel();

    return Material(
      color: cs.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (c.anexo != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6, left: 6, right: 6),
                child: Row(children: [
                  const Icon(Icons.attach_file, size: 18),
                  const SizedBox(width: 4),
                  Expanded(child: Text(c.anexo!.nome, overflow: TextOverflow.ellipsis)),
                  IconButton(onPressed: c.limparAnexo, icon: const Icon(Icons.close, size: 18), tooltip: 'Remover anexo'),
                ]),
              ),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (c.gravando) ...[
                IconButton(
                  onPressed: () => c.pararGravacao(enviar: false),
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Cancelar gravação',
                ),
                Expanded(child: _BarraGravando(inicio: c.inicioGravacao!)),
              ] else ...[
                IconButton(
                  onPressed: bloqueado ? null : _anexar,
                  icon: const Icon(Icons.attach_file),
                  tooltip: 'Anexar arquivo',
                ),
                Expanded(
                  child: TextField(
                    controller: _texto,
                    focusNode: _foco,
                    enabled: !bloqueado,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 4000,
                    textCapitalization: TextCapitalization.sentences,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      hintText: bloqueado ? 'Atendimento encerrado' : 'Digite sua mensagem…',
                      counterText: '',
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              if (vazio && !c.gravando)
                IconButton.filled(
                  onPressed: bloqueado ? null : _gravar,
                  style: IconButton.styleFrom(backgroundColor: Cores.marca, foregroundColor: Colors.white),
                  icon: const Icon(Icons.mic_none_rounded),
                  tooltip: 'Gravar áudio',
                )
              else
                IconButton.filled(
                  onPressed: bloqueado ? null : _enviar,
                  style: IconButton.styleFrom(backgroundColor: Cores.marca, foregroundColor: Colors.white),
                  icon: const Icon(Icons.send_rounded),
                  tooltip: 'Enviar',
                ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _BarraGravando extends StatelessWidget {
  final DateTime inicio;
  const _BarraGravando({required this.inicio});

  @override
  Widget build(BuildContext context) {
    final s = DateTime.now().difference(inicio).inSeconds;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(22)),
      child: Row(children: [
        const Icon(Icons.fiber_manual_record, color: Cores.perigo, size: 14),
        const SizedBox(width: 8),
        Text('${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}', style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
        const SizedBox(width: 10),
        const Text('Gravando… toque em enviar'),
      ]),
    );
  }
}
