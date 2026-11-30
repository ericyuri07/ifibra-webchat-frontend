// Funções que dependem da plataforma (web x Android/iOS), escolhidas na compilação.
export 'plataforma_io.dart' if (dart.library.js_interop) 'plataforma_web.dart';
