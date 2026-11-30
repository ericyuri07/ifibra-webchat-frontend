# Chat de atendimento iFibra (app Flutter)

App do chat de atendimento da iFibra, em **Flutter**: o mesmo código gera a versão **web**, **Android** e **iOS**.
Fala só com o back-end em Laravel ([ifibra-webchat-backend](https://github.com/ericyuri07/ifibra-webchat-backend)),
que guarda os tokens do Opa! Suite e recebe o webhook.

## O que faz

- Texto, anexos (foto, PDF, documento) e **áudio nos dois sentidos**: player no balão e gravação pelo microfone
  (navegador grava Opus/WebM; Safari e o app gravam AAC/M4A).
- Áudio OGG do atendente toca no iPhone/Safari pela versão MP3 que o back-end converte (`urlMp3`).
- **Notificações**: Web Push na web (VAPID) e Firebase (FCM) no Android/iOS. Com a aba aberta em segundo plano: aviso local, bipe e contador no título.
- **Volta para a conversa**: histórico guardado no aparelho por 24 h (e buscado no servidor se sumir). Encerrado, o app continua olhando devagar e reabre se o Opa escrever de novo (ex.: pesquisa de satisfação).
- Mesmo contato no Opa entre conversas no mesmo aparelho; link personalizado `?t=` (WhatsApp → chat) e `?assunto=` na web.
- Avisos de massiva/manutenção, sons, encerrar, nova conversa, instalar como app (PWA). Tema claro/escuro com as cores da iFibra.

## Estrutura

| Arquivo | Função |
|---|---|
| `lib/config.dart` | Configuração por `--dart-define` (endereço da API, VAPID, Firebase, contatos) |
| `lib/core/api.dart` | Única camada que fala com o back-end |
| `lib/core/chat_controller.dart` | Lógica do chat (sem interface) |
| `lib/core/estado.dart` | O que fica salvo no aparelho |
| `lib/ui/` | Telas: balões, player de áudio, campo de digitação, avisos |
| `lib/push/` | Notificações (web: `web/push.js` + `web/sw.js`; celular: Firebase) |
| `Dockerfile`, `Caddyfile` | Imagem da versão web; o Caddy também repassa `/webchat` e `/opa` para o back-end |

## Rodar

```bash
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000/webchat
flutter test
```

`--dart-define` aceitos: `API_BASE_URL` (pode ser relativo, ex. `/webchat`, quando o app e a API estão no mesmo endereço),
`VAPID_PUBLIC_KEY`, `TELEFONE`, `WHATSAPP_URL`, `SITE_URL`, `PRIVACIDADE_URL`,
`FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_ANDROID_APP_ID`, `FIREBASE_IOS_APP_ID`, `FIREBASE_IOS_BUNDLE_ID`.

## Web no VPS

O `docker-compose.yml` do back-end constrói esta pasta (espera as duas lado a lado:
`/opt/ifibra/ifibra-webchat-backend` e `/opt/ifibra/ifibra-webchat-frontend`). Veja o `COMO-TESTAR.md` do back-end.

Build manual: `flutter build web --release --no-web-resources-cdn --dart-define=API_BASE_URL=/webchat`
e apague `build/web/flutter_service_worker.js` (o chat usa o próprio `sw.js`).

## Android e iOS

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://<seu-endereço>/webchat \
  --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_SENDER_ID=... --dart-define=FIREBASE_ANDROID_APP_ID=...
flutter build ipa --release ... --dart-define=FIREBASE_IOS_APP_ID=...   # precisa de Mac com Xcode
```

Notificações no celular:
1. Crie um projeto em console.firebase.google.com com um app Android (`br.com.ifibratelecom.ifibra_chat`) e um iOS (`br.com.ifibratelecom.ifibraChat`). Os valores dos `--dart-define` estão nas configurações de cada app.
2. iOS: envie a chave APNs (.p8) em Firebase → Cloud Messaging e ligue "Push Notifications" e "Background Modes → Remote notifications" no Xcode.
3. No back-end, configure `FCM_CREDENTIALS` com o JSON da conta de serviço.

Sem Firebase o app funciona, só não avisa com o app fechado.

Ainda não feito: deep link no celular para o link personalizado `?t=`.
