import 'package:material_ui/material_ui.dart';

import 'core/chat_controller.dart';
import 'ui/chat_page.dart';
import 'ui/tema.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final c = ChatController();
  runApp(IFibraChatApp(c: c));
  c.iniciar();
}

class IFibraChatApp extends StatelessWidget {
  final ChatController c;
  const IFibraChatApp({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Atendimento · iFibra',
      debugShowCheckedModeBanner: false,
      theme: temaIFibra(Brightness.light),
      darkTheme: temaIFibra(Brightness.dark),
      home: ChatPage(c: c),
    );
  }
}
