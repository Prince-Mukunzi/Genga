import 'dart:ui';

import 'package:flutter/cupertino.dart' show BuildContext, CupertinoColors;

abstract final class GengaColors {
  static Color dynamicAccent(BuildContext context) => offWhite;

  // ── Backgrounds ──
  static const Color background = Color(0xFF0C0C0E);
  static const Color surface = Color(0xFF161619);
  static const Color surfaceElevated = Color(0xFF1E1E22);

  // ── Accent ──
  static const Color accent = Color(0xFF34C759);
  static const Color accentDim = Color(0x1F34C759);

  // ── Buttons and active pills ──
  static const Color offWhite = Color(0xFFEDEAE4);
  static const Color onOffWhite = Color(0xFF17171A);

  // ── Text ──
  static const Color textPrimary = Color(0xFFE8E6E3);
  static const Color textSecondary = Color(0xFFA1A1A6);
  static const Color textTertiary = Color(0xFF86868B);

  // ── On-card (content drawn over account cards and the wallet pocket) ──
  static const Color onCard = Color(0xFFF6EDE3);
  static const Color onCardStrong = Color(0xFFFFFFFF);
  static const Color onCardMuted = Color(0xB3FFFFFF);
  static const Color onCardFaint = Color(0x80FFFFFF);
  static const Color onCardChip = Color(0x33FFFFFF);
  static const Color onCardChipSoft = Color(0x26FFFFFF);

  // ── Semantic ──
  static const Color expense = Color(0xFFFF453A);
  static const Color income = Color(0xFF30D158);
  static const Color transfer = Color(0xFF5AC8FA);

  // ── Borders ──
  static const Color border = Color(0x0FFFFFFF);
  static const Color borderLight = Color(0x1AFFFFFF);

  // ── System ──
  static const Color destructive = Color(0xFFFF453A);
  static const Color warning = Color(0xFFFF9F0A);

  static const Color destructiveFill = Color(0x1AFF453A);
  static const Color destructiveBorder = Color(0x4DFF453A);

  // ── Neutrals ──
  static const Color transparent = Color(0x00000000);
  static const Color clearWhite = Color(0x00FFFFFF);
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color surfaceDeep = Color(0xFF111114);
  static const Color inactiveBar = Color(0xFF3A3A3F);

  // ── Translucent fills and scrims ──
  static const Color fillFaint = Color(0x08FFFFFF);
  static const Color fillSubtle = Color(0x14FFFFFF);
  static const Color fillMedium = Color(0x24FFFFFF);
  static const Color fillStrong = Color(0x40FFFFFF);
  static const Color scrim = Color(0x99000000);
  static const Color scrimSoft = Color(0x4D000000);
  static const Color shadow = Color(0x59000000);
  static const Color splashGlow = Color(0x558C93A6);
  static const Color mutedOffWhite = Color(0xB3EDEAE4);
  static const Color faintOffWhite = Color(0x40EDEAE4);

  // ── Account card edges and sheen ──
  static const Color cardEdgeOnLight = Color(0x1F000000);
  static const Color cardEdgeOnDark = Color(0x24FFFFFF);
  static const Color cardSheenOnLight = Color(0x66FFFFFF);
  static const Color cardSheenOnDark = Color(0x33FFFFFF);

  static Color cardEdge({required bool lightCard}) =>
      lightCard ? cardEdgeOnLight : cardEdgeOnDark;

  static Color cardSheen({required bool lightCard}) =>
      lightCard ? cardSheenOnLight : cardSheenOnDark;

  // ── Icon tints (settings rows, account defaults) ──
  static const Color tintBlue = Color(0xFF3478F6);
  static const Color tintGray = Color(0xFF8E8E93);
  static const Color tintYellow = Color(0xFFFFCC00);
  static const Color tintPink = Color(0xFFFF375F);
  static const Color tintCyan = Color(0xFF5AC8FA);
  static const Color tintIndigo = Color(0xFF6366F1);
  static const Color coffee = Color(0xFFC8864A);
  static const Color qrInk = Color(0xFF1A1A2E);

  // ── Brand (app icon Twilight gradient) ──
  static const Color brandIndigo = Color(0xFF5B57E8);
  static const Color brandIndigoDeep = Color(0xFF3A34B8);
  static const Color brandIndigoNight = Color(0xFF1B1A5E);
  static const Color glassEdge = Color(0x8CFFFFFF);

  // ── Leather wallet pocket ──
  static const Color walletTop = Color(0xFF2B2B2F);
  static const Color walletBottom = Color(0xFF18181B);
  static const Color walletSheen = Color(0x1FFFFFFF);
  static const Color walletEdge = Color(0x24FFFFFF);
  static const Color walletStitch = Color(0x4DEDEAE4);
  static const Color walletRivetHole = Color(0xFF0E0E10);
  static const Color walletRivetLight = Color(0xFF8A8A90);
  static const Color walletRivetDark = Color(0xFF3A3A3F);

  // ── Paper receipt (split, IOUs, savings circles) ──
  static const Color receiptPaper = offWhite;
  static const Color receiptInk = onOffWhite;
  static const Color receiptMuted = Color(0xFF6E6C68);
  static const Color receiptRule = Color(0xFFBDB9B2);
  static const Color receiptOwed = Color(0xFF1E8E3E);
  static const Color receiptOwe = Color(0xFFC4302B);

  // ── iOS Shortcuts replica (MoMo capture guide) ──
  static const Color iosBlue = CupertinoColors.systemBlue;
  static const Color iosCard = Color(0xFF1C1C1E);
  static const Color iosLine = Color(0xFF2C2C2E);
  static const Color iosIndigo = Color(0xFF5E5CE6);

  // ── Category palette ──
  static const List<Color> categoryPalette = [
    Color(0xFF5AC8FA), // blue
    Color(0xFFFF9F0A), // orange
    Color(0xFFFF375F), // pink
    Color(0xFF30D158), // green
    Color(0xFFAF52DE), // purple
    Color(0xFFFF453A), // red
    Color(0xFFFFD60A), // yellow
    Color(0xFF64D2FF), // cyan
    Color(0xFFBF5AF2), // violet
    Color(0xFFAC8E68), // brown
    Color(0xFF34C759), // emerald
    Color(0xFFFF6482), // coral
  ];
}
