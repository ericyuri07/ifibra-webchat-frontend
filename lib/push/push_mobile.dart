import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../core/api.dart';

bool _firebaseOk = false;

/// Liga o Firebase só se o build recebeu as chaves (--dart-define FIREBASE_*). Sem elas o app
/// funciona normalmente, só não recebe notificação com o app fechado.
Future<void> iniciarPush() async {
  final appId = Platform.isIOS ? AppConfig.firebaseIosAppId : AppConfig.firebaseAndroidAppId;
  if (AppConfig.firebaseApiKey.isEmpty || appId.isEmpty || AppConfig.firebaseProjectId.isEmpty) return;
  try {
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: AppConfig.firebaseApiKey,
        appId: appId,
        messagingSenderId: AppConfig.firebaseSenderId,
        projectId: AppConfig.firebaseProjectId,
        iosBundleId: AppConfig.firebaseIosBundleId,
      ),
    );
    // iOS: mostra a notificação mesmo com o app aberto só se não estiver na tela do chat (o app decide)
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(alert: false, badge: true, sound: false);
    _firebaseOk = true;
    _permissao = _deStatus((await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus);
  } catch (e) {
    debugPrint('[push] Firebase não iniciou: $e');
  }
}

String _permissao = 'default';

String permissaoPush() => _firebaseOk ? _permissao : 'unsupported';

Future<String> pedirPermissaoPush() async {
  if (!_firebaseOk) return 'unsupported';
  final s = await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
  return _permissao = _deStatus(s.authorizationStatus);
}

String _deStatus(AuthorizationStatus s) => switch (s) {
      AuthorizationStatus.authorized || AuthorizationStatus.provisional => 'granted',
      AuthorizationStatus.denied => 'denied',
      _ => 'default',
    };

Future<void> registrarPush(ChatApi api, String atendimentoId) async {
  if (!_firebaseOk) return;
  final s = await FirebaseMessaging.instance.getNotificationSettings();
  if (s.authorizationStatus != AuthorizationStatus.authorized && s.authorizationStatus != AuthorizationStatus.provisional) {
    return;
  }
  _permissao = 'granted';
  if (Platform.isIOS && await FirebaseMessaging.instance.getAPNSToken() == null) {
    await Future<void>.delayed(const Duration(seconds: 2)); // o token APNs chega um pouco depois
  }
  // getToken/onTokenRefresh: token de registro clássico, aceito pela API HTTP v1 do FCM que o back-end usa.
  // ignore: deprecated_member_use
  final token = await FirebaseMessaging.instance.getToken();
  if (token != null) await api.registrarPush(atendimentoId, tokenFcm: token);
  // ignore: deprecated_member_use
  FirebaseMessaging.instance.onTokenRefresh.listen((t) => api.registrarPush(atendimentoId, tokenFcm: t));
}

/// Com o app aberto a mensagem já aparece na tela; com ele fechado quem avisa é o FCM.
void notificarLocal(String titulo, String corpo) {}

void bipe() => SystemSound.play(SystemSoundType.alert);

bool precisaInstalarNoIOS() => false;

bool podeInstalar() => false;

Future<bool> instalarApp() async => false;
