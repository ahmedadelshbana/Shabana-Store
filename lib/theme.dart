import 'package:flutter/material.dart';

import 'l10n.dart';
import 'store.dart';

/// ألوان المتجر في الوضعين: فاتح وغامق
class P {
  final bool dark;
  final Color bg, surface, surface2, text, text2, text3, line, accent, onAccent, gold, danger, tonal;

  const P._({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.text2,
    required this.text3,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.gold,
    required this.danger,
    required this.tonal,
  });

  static const light = P._(
    dark: false,
    bg: Color(0xFFF3F4F7),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF0F2F5),
    text: Color(0xFF0B0E14),
    text2: Color(0xFF5B6472),
    text3: Color(0xFF98A1AE),
    line: Color(0xFFE3E6EB),
    accent: Color(0xFF0A9C86),
    onAccent: Colors.white,
    gold: Color(0xFFD9921A),
    danger: Color(0xFFD9483B),
    tonal: Color(0xFFEDEFF3),
  );

  static const darkP = P._(
    dark: true,
    bg: Color(0xFF080B10),
    surface: Color(0xFF12171E),
    surface2: Color(0xFF1A2129),
    text: Color(0xFFF4F6F8),
    text2: Color(0xFFA3AEBB),
    text3: Color(0xFF6B7785),
    line: Color(0xFF232B35),
    accent: Color(0xFF4FD1BA),
    onAccent: Color(0xFF04120F),
    gold: Color(0xFFF2C66D),
    danger: Color(0xFFFF7A6B),
    tonal: Color(0xFF222A34),
  );

  static P of(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? darkP : light;
}

extension PX on BuildContext {
  P get p => P.of(this);
  /// الحركة الأقل: لو الجهاز طالبها أو المستخدم اختارها من الإعدادات
  bool get reduceMotion => (MediaQuery.maybeDisableAnimationsOf(this) ?? false) || motionPref.value == 'reduced';
  bool get tv => isTv.value;
}

String get fontFamily => isEn ? 'Inter' : 'PlexArabic';
List<String> get fontFallback => isEn ? const ['PlexArabic'] : const ['Inter'];

ThemeData buildTheme(Brightness b) {
  final p = b == Brightness.dark ? P.darkP : P.light;
  final base = ThemeData(
    brightness: b,
    useMaterial3: true,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    scaffoldBackgroundColor: p.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: b,
      primary: p.accent,
      onPrimary: p.onAccent,
      surface: p.surface,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    focusColor: Colors.transparent,
    hoverColor: Colors.transparent,
    dividerColor: p.line,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.dark ? const Color(0xFF26303B) : const Color(0xFF1E252E),
      contentTextStyle: TextStyle(fontFamily: fontFamily, color: Colors.white, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : p.text3),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.accent : p.tonal),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
    }),
  );
}

/// أحجام الخطوط
class T {
  static const largeTitle = TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.7, height: 1.1);
  static const title = TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.35, height: 1.2);
  static const headline = TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, height: 1.3);
  static const body = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w400, height: 1.5);
  static const sub = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400, height: 1.4);
  static const caption = TextStyle(fontSize: 11, fontWeight: FontWeight.w500, height: 1.3);
  static const eyebrow = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, height: 1.2);
}
