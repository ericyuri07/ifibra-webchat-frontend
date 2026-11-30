import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

/// Na web o gravador devolve um endereço blob: com o áudio.
Future<Uint8List> lerGravacao(String caminho) async {
  final r = await http.get(Uri.parse(caminho));
  web.URL.revokeObjectURL(caminho);
  return r.bodyBytes;
}

String? enderecoAtual() => web.window.location.href.split('?').first;

Map<String, String> parametrosUrl() => Uri.parse(web.window.location.href).queryParameters;

/// Tira ?t= e ?assunto= da barra (não deixa o token visível nem reenvia ao recarregar).
void limparParametrosUrl() {
  final l = web.window.location;
  if (l.search.isNotEmpty) web.window.history.replaceState(null, '', l.pathname + l.hash);
}

bool get ehIOS {
  final ua = web.window.navigator.userAgent;
  return RegExp('iPhone|iPad|iPod').hasMatch(ua) ||
      (web.window.navigator.platform == 'MacIntel' && web.window.navigator.maxTouchPoints > 1);
}

void atualizarTituloPagina(String titulo) => web.document.title = titulo;

bool get paginaVisivel => web.document.visibilityState == 'visible';

final StreamController<bool> _visibilidade = StreamController<bool>.broadcast(onListen: () {
  web.document.addEventListener(
      'visibilitychange', ((web.Event _) => _visibilidade.add(paginaVisivel)).toJS);
});

Stream<bool> get mudouVisibilidade => _visibilidade.stream;

/// Na web o caminho é ignorado (o gravador devolve um blob:).
Future<String> caminhoGravacao(String ext) async => '';

bool get ehWeb => true;
