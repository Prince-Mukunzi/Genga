import 'package:flutter/cupertino.dart';

import 'colors.dart';

abstract final class GengaTypography {
  static const TextStyle largeTitle = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: GengaColors.textPrimary,
  );

  static const TextStyle title1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: GengaColors.textPrimary,
  );

  static const TextStyle title2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: GengaColors.textPrimary,
  );

  static const TextStyle title3 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: GengaColors.textPrimary,
  );

  static const TextStyle headline = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    color: GengaColors.textPrimary,
  );

  static const TextStyle body = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w400,
    color: GengaColors.textPrimary,
  );

  static const TextStyle callout = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: GengaColors.textPrimary,
  );

  static const TextStyle subhead = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: GengaColors.textSecondary,
  );

  static const TextStyle footnote = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: GengaColors.textSecondary,
  );

  static const TextStyle caption1 = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: GengaColors.textTertiary,
  );

  static const TextStyle caption2 = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w400,
    color: GengaColors.textTertiary,
  );

  // ── Specialized ──

  static const TextStyle amountEntry = TextStyle(
    fontSize: 76,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.textPrimary,
  );

  static const TextStyle amountFeature = TextStyle(
    fontSize: 60,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.textPrimary,
  );

  static const TextStyle amountDetail = TextStyle(
    fontSize: 48,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.textPrimary,
  );

  static const TextStyle amountCompact = TextStyle(
    fontSize: 42,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    color: GengaColors.textPrimary,
  );

  static const TextStyle amountLarge = TextStyle(
    fontSize: 40,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.textPrimary,
  );

  static const TextStyle amountMedium = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.textPrimary,
  );

  static const TextStyle amountHero = TextStyle(
    fontSize: 38,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.onCard,
  );

  static const TextStyle amountCard = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.offWhite,
    decoration: TextDecoration.none,
  );

  static const TextStyle amountRow = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.textPrimary,
  );

  static const TextStyle amountSmall = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.textPrimary,
  );

  static const TextStyle keypad = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.w500,
    color: GengaColors.textPrimary,
  );

  static const TextStyle emoji = TextStyle(fontSize: 20);

  static const TextStyle emojiSmall = TextStyle(fontSize: 14);

  static const TextStyle heroTitle = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    color: GengaColors.textPrimary,
  );

  static const TextStyle amountTile = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.textPrimary,
  );

  /// Small print drawn on account cards and the wallet pocket, which sit
  /// outside any DefaultTextStyle and must not inherit the debug underline.
  static const TextStyle cardLabel = TextStyle(
    fontSize: 13,
    decoration: TextDecoration.none,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle cardCaption = TextStyle(
    fontSize: 12,
    decoration: TextDecoration.none,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  // ── Paper receipt ──

  static const TextStyle receiptCaption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.6,
    color: GengaColors.receiptMuted,
    decoration: TextDecoration.none,
  );

  static const TextStyle receiptAmount = TextStyle(
    fontSize: 44,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.receiptInk,
    decoration: TextDecoration.none,
  );

  static const TextStyle receiptLine = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.receiptInk,
    decoration: TextDecoration.none,
  );

  static const TextStyle receiptTotal = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
    color: GengaColors.receiptInk,
    decoration: TextDecoration.none,
  );
}
