/// Configuração do app, passada na hora do build com --dart-define (nada de segredo aqui).
///
///   flutter build web --dart-define=API_BASE_URL=https://chat-api.exemplo.com.br/webchat \
///                     --dart-define=VAPID_PUBLIC_KEY=...
///
/// Veja README.md para a lista completa.
class AppConfig {
  /// URL da API do back-end Laravel (com o prefixo /webchat).
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000/webchat');

  /// Chave pública VAPID (Web Push). Vazia = só avisos com a aba aberta.
  static const vapidPublicKey = String.fromEnvironment('VAPID_PUBLIC_KEY');

  // Firebase (só Android/iOS). Vazio = app funciona, mas sem notificação com o app fechado.
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const firebaseAndroidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const firebaseIosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const firebaseIosBundleId = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID', defaultValue: 'br.com.ifibratelecom.ifibraChat');

  // Textos e contatos
  static const titulo = 'Atendimento iFibra';
  static const mensagemBoasVindas = 'Olá! 👋 Sou a assistente virtual da iFibra.\nComo posso te ajudar? É só escrever sua dúvida.';
  static const telefone = String.fromEnvironment('TELEFONE', defaultValue: '');
  static const whatsappUrl = String.fromEnvironment('WHATSAPP_URL', defaultValue: '');
  static const siteUrl = String.fromEnvironment('SITE_URL', defaultValue: 'https://ifibratelecom.com.br');
  static const privacidadeUrl = String.fromEnvironment('PRIVACIDADE_URL', defaultValue: 'https://ifibratelecom.com.br');

  static const maxArquivoMB = 10;
  static const maxGravacao = Duration(minutes: 3);
  static const intervaloPolling = Duration(seconds: 3);
  static const intervaloPollingEncerrado = Duration(seconds: 20);
  static const intervaloAvisos = Duration(minutes: 2);
  static const validadeSessao = Duration(hours: 24);
}
