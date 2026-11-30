import 'dart:io';
import 'dart:typed_data';

/// Lê o arquivo gravado pelo microfone (Android/iOS devolvem um caminho).
Future<Uint8List> lerGravacao(String caminho) async {
  final f = File(caminho);
  final b = await f.readAsBytes();
  try {
    await f.delete();
  } catch (_) {}
  return b;
}

/// Endereço da página atual (só faz sentido na web).
String? enderecoAtual() => null;

/// Parâmetros da URL (?t=token&assunto=...). No app vêm de deep link (não implementado ainda).
Map<String, String> parametrosUrl() => const {};

void limparParametrosUrl() {}

bool get ehIOS => Platform.isIOS;

void atualizarTituloPagina(String titulo) {}

bool get paginaVisivel => true;

Stream<bool> get mudouVisibilidade => const Stream.empty();

/// Onde o gravador salva o áudio no aparelho.
Future<String> caminhoGravacao(String ext) async =>
    '${Directory.systemTemp.path}/audio-${DateTime.now().millisecondsSinceEpoch}.$ext';

bool get ehWeb => false;
