import 'package:material_ui/material_ui.dart';

const brandGreen = Color(0xFF0F7B5F);
const brandGold = Color(0xFFC9A227);

/// Light gray theme with a green accent (see docs/PROJECT_SPEC.md).
ThemeData buildTheme(Brightness b) {
  var scheme = ColorScheme.fromSeed(
    seedColor: brandGreen,
    brightness: b,
    primary: b == Brightness.light ? brandGreen : null,
  );
  if (b == Brightness.light) {
    scheme = scheme.copyWith(
      surface: const Color(0xFFF1F3F2),
      surfaceContainerLow: Colors.white,
      surfaceContainer: const Color(0xFFE8EBEA),
    );
  }
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(centerTitle: true, backgroundColor: scheme.surface),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}

const quranFont = 'AmiriQuran';

/// Style for Quran text (bundled Amiri Quran font supports all Uthmani marks).
TextStyle arabicStyle(BuildContext context, double size) =>
    TextStyle(fontFamily: quranFont, fontSize: size, height: 2.1, color: Theme.of(context).colorScheme.onSurface);
