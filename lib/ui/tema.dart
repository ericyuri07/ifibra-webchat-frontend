import 'package:material_ui/material_ui.dart';

/// Cores do site ifibratelecom.com.br
class Cores {
  static const marca = Color(0xFFF46A2C);
  static const marcaEscura = Color(0xFFD9561A);
  static const tinta = Color(0xFF141414);
  static const ok = Color(0xFF1FAE63);
  static const perigo = Color(0xFFD23A3A);
}

ThemeData temaIFibra(Brightness b) {
  final escuro = b == Brightness.dark;
  final esquema = ColorScheme.fromSeed(
    seedColor: Cores.marca,
    brightness: b,
    primary: Cores.marca,
    onPrimary: Colors.white,
    surface: escuro ? const Color(0xFF1B1A19) : Colors.white,
    surfaceContainerLowest: escuro ? const Color(0xFF121212) : const Color(0xFFFBFAF8),
    surfaceContainerHigh: escuro ? const Color(0xFF262523) : const Color(0xFFF3F1ED),
    onSurfaceVariant: escuro ? const Color(0xFFA8A49C) : const Color(0xFF6F6C66),
    outlineVariant: escuro ? const Color(0x1AFFFFFF) : const Color(0xFFE6E2DB),
  );
  return ThemeData(
    colorScheme: esquema,
    useMaterial3: true,
    scaffoldBackgroundColor: esquema.surfaceContainerLowest,
    fontFamily: 'Inter',
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: esquema.surfaceContainerHigh,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    ),
  );
}
