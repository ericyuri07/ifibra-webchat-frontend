import 'dart:convert';
import 'dart:js_interop';

import '../config.dart';
import '../core/api.dart';

@JS('ifibraPush.permissao')
external JSString _permissao();
@JS('ifibraPush.pedirPermissao')
external JSPromise<JSString> _pedirPermissao();
@JS('ifibraPush.inscrever')
external JSPromise<JSString?> _inscrever(JSString vapid);
@JS('ifibraPush.notificar')
external void _notificar(JSString titulo, JSString corpo);
@JS('ifibraPush.bipe')
external void _bipe();
@JS('ifibraPush.precisaInstalarNoIOS')
external JSBoolean _precisaInstalarNoIOS();
@JS('ifibraPush.podeInstalar')
external JSBoolean _podeInstalar();
@JS('ifibraPush.instalar')
external JSPromise<JSBoolean> _instalar();
@JS('ifibraPush')
external JSAny? get _ponte;

bool get _temPonte => _ponte != null;

Future<void> iniciarPush() async {}

/// "granted" | "denied" | "default" | "unsupported"
String permissaoPush() => _temPonte ? _permissao().toDart : 'unsupported';

Future<String> pedirPermissaoPush() async => _temPonte ? (await _pedirPermissao().toDart).toDart : 'unsupported';

/// Inscreve o navegador e manda a inscrição ao back-end. Sem VAPID, só valem os avisos com a aba aberta.
Future<void> registrarPush(ChatApi api, String atendimentoId) async {
  if (!_temPonte || AppConfig.vapidPublicKey.isEmpty || permissaoPush() != 'granted') return;
  final s = (await _inscrever(AppConfig.vapidPublicKey.toJS).toDart)?.toDart;
  if (s == null) return;
  await api.registrarPush(atendimentoId, inscricaoWeb: Map<String, dynamic>.from(jsonDecode(s) as Map));
}

void notificarLocal(String titulo, String corpo) {
  if (_temPonte) _notificar(titulo.toJS, corpo.toJS);
}

void bipe() {
  if (_temPonte) _bipe();
}

bool precisaInstalarNoIOS() => _temPonte && _precisaInstalarNoIOS().toDart;

bool podeInstalar() => _temPonte && _podeInstalar().toDart;

Future<bool> instalarApp() async => _temPonte && (await _instalar().toDart).toDart;
