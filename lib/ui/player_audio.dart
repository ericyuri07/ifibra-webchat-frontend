import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

/// Player de áudio no balão: play/pausa, barra de progresso e tempo.
/// Toca o link do servidor ou, antes da confirmação do envio, os bytes gravados no aparelho.
class PlayerAudio extends StatefulWidget {
  final String? url;
  final String? urlAlternativa; // MP3 convertido pelo back-end (iPhone/Safari não tocam OGG)
  final Uint8List? bytes;
  final String tipo;
  final Color cor;
  const PlayerAudio({super.key, this.url, this.urlAlternativa, this.bytes, this.tipo = '', required this.cor});

  @override
  State<PlayerAudio> createState() => _PlayerAudioState();
}

class _PlayerAudioState extends State<PlayerAudio> {
  AudioPlayer? _player;
  final _subs = <StreamSubscription>[];
  PlayerState _estado = PlayerState.stopped;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _carregando = false;
  bool _erro = false;
  bool _usouAlternativa = false;

  AudioPlayer _criar() {
    final p = AudioPlayer();
    _subs
      ..add(p.onPlayerStateChanged.listen((s) => mounted ? setState(() => _estado = s) : null))
      ..add(p.onPositionChanged.listen((d) => mounted ? setState(() => _pos = d) : null))
      ..add(p.onDurationChanged.listen((d) => mounted ? setState(() => _dur = d) : null))
      ..add(p.onPlayerComplete.listen((_) => mounted ? setState(() => _pos = Duration.zero) : null));
    return p;
  }

  Future<void> _alternar() async {
    final p = _player ??= _criar();
    if (_estado == PlayerState.playing) {
      await p.pause();
      return;
    }
    if (_estado == PlayerState.paused) {
      await p.resume();
      return;
    }
    setState(() {
      _carregando = true;
      _erro = false;
    });
    try {
      await p.play(_fonte(alternativa: _usouAlternativa));
    } catch (_) {
      // formato não suportado aqui (ex.: OGG no iPhone): tenta a versão MP3 do back-end
      if (!_usouAlternativa && widget.urlAlternativa != null) {
        _usouAlternativa = true;
        try {
          await p.play(_fonte(alternativa: true));
        } catch (_) {
          _erro = true;
        }
      } else {
        _erro = true;
      }
    }
    if (mounted) setState(() => _carregando = false);
  }

  Source _fonte({required bool alternativa}) {
    if (alternativa && widget.urlAlternativa != null) return UrlSource(widget.urlAlternativa!);
    if (widget.url != null && widget.url!.isNotEmpty) return UrlSource(widget.url!);
    return BytesSource(widget.bytes!, mimeType: widget.tipo.isEmpty ? null : widget.tipo);
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    super.dispose();
  }

  String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final tocando = _estado == PlayerState.playing;
    final total = _dur.inMilliseconds;
    return SizedBox(
      width: 240,
      child: Row(children: [
        SizedBox(
          width: 40,
          height: 40,
          child: _carregando
              ? Padding(padding: const EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2, color: widget.cor))
              : IconButton(
                  onPressed: _alternar,
                  tooltip: tocando ? 'Pausar' : 'Ouvir áudio',
                  icon: Icon(_erro ? Icons.error_outline : (tocando ? Icons.pause_rounded : Icons.play_arrow_rounded), color: widget.cor),
                ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: SliderComponentShape.noOverlay,
              activeTrackColor: widget.cor,
              inactiveTrackColor: widget.cor.withValues(alpha: 0.3),
              thumbColor: widget.cor,
            ),
            child: Slider(
              value: total == 0 ? 0 : (_pos.inMilliseconds / total).clamp(0.0, 1.0),
              onChanged: total == 0 ? null : (v) => _player?.seek(Duration(milliseconds: (v * total).round())),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          _erro ? 'Erro' : _fmt(tocando || _pos > Duration.zero ? _pos : _dur),
          style: TextStyle(fontSize: 12, color: widget.cor, fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ]),
    );
  }
}
