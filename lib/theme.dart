import 'package:flutter/material.dart';
import 'package:quizzy_core/quizzy_core.dart';

/// Couleurs : un tapis de jeu vert sapin, des cartes claires posées dessus.
abstract final class Q {
  static const table = Color(0xFF0F3B33);
  static const tableLight = Color(0xFF1A5247);
  static const tableEdge = Color(0xFF3E7568);
  static const card = Color(0xFFF9FBF7);
  static const cardEdge = Color(0xFFD5DFD8);
  static const ink = Color(0xFF10231F);
  static const inkSoft = Color(0xFF4C625B);
  static const mint = Color(0xFFBFDCD2);
  static const gold = Color(0xFFFFD34E);
  static const right = Color(0xFF3CC596);
  static const wrong = Color(0xFFF4857E);

  static const h1 = TextStyle(
      fontSize: 30, fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -.5);
  static const h2 =
      TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.2);
  static const strong = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
  static const body = TextStyle(fontSize: 16, height: 1.4);
  static const small = TextStyle(fontSize: 14, height: 1.35);
}

/// Huit teintes assez claires pour porter du texte foncé.
const playerColors = [
  Color(0xFFF7BE3B),
  Color(0xFF5DB2F6),
  Color(0xFF3CC596),
  Color(0xFFBE93F2),
  Color(0xFFF58BB8),
  Color(0xFFF88F50),
  Color(0xFFA5D152),
  Color(0xFFF4857E),
];

extension ThemeLook on QuizTheme {
  Color get color => playerColors[index];
  IconData get icon => switch (this) {
        QuizTheme.histoire => Icons.account_balance,
        QuizTheme.geographie => Icons.public,
        QuizTheme.sciences => Icons.science,
        QuizTheme.arts => Icons.palette,
        QuizTheme.cinema => Icons.movie,
        QuizTheme.sport => Icons.sports_soccer,
        QuizTheme.nature => Icons.eco,
        QuizTheme.gastronomie => Icons.restaurant,
      };
}

ThemeData buildTheme() {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  const label = TextStyle(
      fontFamily: 'Bricolage', fontSize: 17, fontWeight: FontWeight.w800);
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Bricolage',
    colorScheme: ColorScheme.fromSeed(
      seedColor: Q.table,
      primary: Q.table,
      secondary: Q.gold,
      surface: Q.card,
      onSurface: Q.ink,
    ),
    scaffoldBackgroundColor: Q.table,
  );
  return base.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Q.gold,
        foregroundColor: Q.ink,
        disabledBackgroundColor: Q.tableLight,
        disabledForegroundColor: Q.mint,
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: shape,
        textStyle: label,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Q.tableEdge, width: 1.5),
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: shape,
        textStyle: label,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Q.cardEdge),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Q.cardEdge),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Q.ink,
      contentTextStyle: const TextStyle(
          fontFamily: 'Bricolage', fontSize: 15, color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
  );
}
