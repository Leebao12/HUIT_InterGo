import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Centralized semantic color tokens for InternGo (Light & Dark).
///
/// Every screen and widget should read colors via `context.appColors`
/// or `Theme.of(context).colorScheme` instead of hardcoding hex values.
@immutable
class InternGoColors extends ThemeExtension<InternGoColors> {
  const InternGoColors({
    required this.brightness,
    required this.primary,
    required this.primaryDeep,
    required this.primarySurface,
    required this.teal,
    required this.tealSurface,
    required this.success,
    required this.successSurface,
    required this.warning,
    required this.warningSurface,
    required this.warningText,
    required this.danger,
    required this.dangerSurface,
    required this.info,
    required this.infoSurface,
    required this.background,
    required this.surfaceCard,
    required this.surfaceElevated,
    required this.surfaceMuted,
    required this.borderSubtle,
    required this.borderStrong,
    required this.textHeading,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.heroGradientStart,
    required this.heroGradientEnd,
    required this.heroText,
    required this.heroSubtext,
    required this.heroChipBg,
    required this.heroChipBorder,
    required this.chatBubbleOwn,
    required this.chatBubbleOwnText,
    required this.chatBubbleOther,
    required this.chatBubbleOtherText,
    required this.chatNoticeBg,
    required this.chatNoticeText,
    required this.shimmerBase,
    required this.shimmerHighlight,
    required this.navShadow,
  });

  final Brightness brightness;
  final Color primary;
  final Color primaryDeep;
  final Color primarySurface;
  final Color teal;
  final Color tealSurface;
  final Color success;
  final Color successSurface;
  final Color warning;
  final Color warningSurface;
  final Color warningText;
  final Color danger;
  final Color dangerSurface;
  final Color info;
  final Color infoSurface;
  final Color background;
  final Color surfaceCard;
  final Color surfaceElevated;
  final Color surfaceMuted;
  final Color borderSubtle;
  final Color borderStrong;
  final Color textHeading;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color heroGradientStart;
  final Color heroGradientEnd;
  final Color heroText;
  final Color heroSubtext;
  final Color heroChipBg;
  final Color heroChipBorder;
  final Color chatBubbleOwn;
  final Color chatBubbleOwnText;
  final Color chatBubbleOther;
  final Color chatBubbleOtherText;
  final Color chatNoticeBg;
  final Color chatNoticeText;
  final Color shimmerBase;
  final Color shimmerHighlight;
  final Color navShadow;

  static const light = InternGoColors(
    brightness: Brightness.light,
    primary: Color(0xFF0C7FF2),
    primaryDeep: Color(0xFF0758C9),
    primarySurface: Color(0xFFEAF4FF),
    teal: Color(0xFF0E9384),
    tealSurface: Color(0xFFE6F7F5),
    success: Color(0xFF027A48),
    successSurface: Color(0xFFECFDF3),
    warning: Color(0xFFF79009),
    warningSurface: Color(0xFFFFFAEB),
    warningText: Color(0xFFB54708),
    danger: Color(0xFFB42318),
    dangerSurface: Color(0xFFFEF3F2),
    info: Color(0xFF155EEF),
    infoSurface: Color(0xFFEEF4FF),
    background: Color(0xFFF5F7FA),
    surfaceCard: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF9FAFB),
    surfaceMuted: Color(0xFFF2F4F7),
    borderSubtle: Color(0xFFE4E7EC),
    borderStrong: Color(0xFFD0D5DD),
    textHeading: Color(0xFF0B1F3A),
    textPrimary: Color(0xFF101828),
    textSecondary: Color(0xFF475467),
    textMuted: Color(0xFF667085),
    heroGradientStart: Color(0xFF0B3B8C),
    heroGradientEnd: Color(0xFF0C7FF2),
    heroText: Color(0xFFFFFFFF),
    heroSubtext: Color(0xFFDCEBFF),
    heroChipBg: Color(0x29FFFFFF),
    heroChipBorder: Color(0x3DFFFFFF),
    chatBubbleOwn: Color(0xFF0C7FF2),
    chatBubbleOwnText: Color(0xFFFFFFFF),
    chatBubbleOther: Color(0xFFF2F4F7),
    chatBubbleOtherText: Color(0xFF101828),
    chatNoticeBg: Color(0xFFFFF7E6),
    chatNoticeText: Color(0xFF8C5800),
    shimmerBase: Color(0xFFE5EAF2),
    shimmerHighlight: Color(0xFFF7F9FC),
    navShadow: Color(0x140B1F3A),
  );

  static const dark = InternGoColors(
    brightness: Brightness.dark,
    primary: Color(0xFF4DA3FF),
    primaryDeep: Color(0xFF1E78E8),
    primarySurface: Color(0xFF132C4E),
    teal: Color(0xFF2DD4BF),
    tealSurface: Color(0xFF113537),
    success: Color(0xFF34D399),
    successSurface: Color(0xFF0F3328),
    warning: Color(0xFFFBBF24),
    warningSurface: Color(0xFF3A280A),
    warningText: Color(0xFFFCD34D),
    danger: Color(0xFFF87171),
    dangerSurface: Color(0xFF3E1618),
    info: Color(0xFF60A5FA),
    infoSurface: Color(0xFF162B4D),
    background: Color(0xFF0B1120),
    surfaceCard: Color(0xFF131C2E),
    surfaceElevated: Color(0xFF182338),
    surfaceMuted: Color(0xFF1E2B42),
    borderSubtle: Color(0xFF24324B),
    borderStrong: Color(0xFF334666),
    textHeading: Color(0xFFF8FAFC),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFFA3B3C9),
    textMuted: Color(0xFF8B9CB6),
    heroGradientStart: Color(0xFF0F2547),
    heroGradientEnd: Color(0xFF134E96),
    heroText: Color(0xFFF8FAFC),
    heroSubtext: Color(0xFFCFE2FF),
    heroChipBg: Color(0x24FFFFFF),
    heroChipBorder: Color(0x38FFFFFF),
    chatBubbleOwn: Color(0xFF1E78E8),
    chatBubbleOwnText: Color(0xFFFFFFFF),
    chatBubbleOther: Color(0xFF1B273D),
    chatBubbleOtherText: Color(0xFFF1F5F9),
    chatNoticeBg: Color(0xFF33240B),
    chatNoticeText: Color(0xFFFCD34D),
    shimmerBase: Color(0xFF1B263B),
    shimmerHighlight: Color(0xFF263552),
    navShadow: Color(0x55000000),
  );

  @override
  InternGoColors copyWith({
    Brightness? brightness,
    Color? primary,
    Color? primaryDeep,
    Color? primarySurface,
    Color? teal,
    Color? tealSurface,
    Color? success,
    Color? successSurface,
    Color? warning,
    Color? warningSurface,
    Color? warningText,
    Color? danger,
    Color? dangerSurface,
    Color? info,
    Color? infoSurface,
    Color? background,
    Color? surfaceCard,
    Color? surfaceElevated,
    Color? surfaceMuted,
    Color? borderSubtle,
    Color? borderStrong,
    Color? textHeading,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? heroGradientStart,
    Color? heroGradientEnd,
    Color? heroText,
    Color? heroSubtext,
    Color? heroChipBg,
    Color? heroChipBorder,
    Color? chatBubbleOwn,
    Color? chatBubbleOwnText,
    Color? chatBubbleOther,
    Color? chatBubbleOtherText,
    Color? chatNoticeBg,
    Color? chatNoticeText,
    Color? shimmerBase,
    Color? shimmerHighlight,
    Color? navShadow,
  }) {
    return InternGoColors(
      brightness: brightness ?? this.brightness,
      primary: primary ?? this.primary,
      primaryDeep: primaryDeep ?? this.primaryDeep,
      primarySurface: primarySurface ?? this.primarySurface,
      teal: teal ?? this.teal,
      tealSurface: tealSurface ?? this.tealSurface,
      success: success ?? this.success,
      successSurface: successSurface ?? this.successSurface,
      warning: warning ?? this.warning,
      warningSurface: warningSurface ?? this.warningSurface,
      warningText: warningText ?? this.warningText,
      danger: danger ?? this.danger,
      dangerSurface: dangerSurface ?? this.dangerSurface,
      info: info ?? this.info,
      infoSurface: infoSurface ?? this.infoSurface,
      background: background ?? this.background,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      textHeading: textHeading ?? this.textHeading,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      heroGradientStart: heroGradientStart ?? this.heroGradientStart,
      heroGradientEnd: heroGradientEnd ?? this.heroGradientEnd,
      heroText: heroText ?? this.heroText,
      heroSubtext: heroSubtext ?? this.heroSubtext,
      heroChipBg: heroChipBg ?? this.heroChipBg,
      heroChipBorder: heroChipBorder ?? this.heroChipBorder,
      chatBubbleOwn: chatBubbleOwn ?? this.chatBubbleOwn,
      chatBubbleOwnText: chatBubbleOwnText ?? this.chatBubbleOwnText,
      chatBubbleOther: chatBubbleOther ?? this.chatBubbleOther,
      chatBubbleOtherText: chatBubbleOtherText ?? this.chatBubbleOtherText,
      chatNoticeBg: chatNoticeBg ?? this.chatNoticeBg,
      chatNoticeText: chatNoticeText ?? this.chatNoticeText,
      shimmerBase: shimmerBase ?? this.shimmerBase,
      shimmerHighlight: shimmerHighlight ?? this.shimmerHighlight,
      navShadow: navShadow ?? this.navShadow,
    );
  }

  @override
  InternGoColors lerp(covariant ThemeExtension<InternGoColors>? other, double t) {
    if (other is! InternGoColors) return this;
    return InternGoColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryDeep: Color.lerp(primaryDeep, other.primaryDeep, t)!,
      primarySurface: Color.lerp(primarySurface, other.primarySurface, t)!,
      teal: Color.lerp(teal, other.teal, t)!,
      tealSurface: Color.lerp(tealSurface, other.tealSurface, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSurface: Color.lerp(successSurface, other.successSurface, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSurface: Color.lerp(warningSurface, other.warningSurface, t)!,
      warningText: Color.lerp(warningText, other.warningText, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSurface: Color.lerp(dangerSurface, other.dangerSurface, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSurface: Color.lerp(infoSurface, other.infoSurface, t)!,
      background: Color.lerp(background, other.background, t)!,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textHeading: Color.lerp(textHeading, other.textHeading, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      heroGradientStart: Color.lerp(heroGradientStart, other.heroGradientStart, t)!,
      heroGradientEnd: Color.lerp(heroGradientEnd, other.heroGradientEnd, t)!,
      heroText: Color.lerp(heroText, other.heroText, t)!,
      heroSubtext: Color.lerp(heroSubtext, other.heroSubtext, t)!,
      heroChipBg: Color.lerp(heroChipBg, other.heroChipBg, t)!,
      heroChipBorder: Color.lerp(heroChipBorder, other.heroChipBorder, t)!,
      chatBubbleOwn: Color.lerp(chatBubbleOwn, other.chatBubbleOwn, t)!,
      chatBubbleOwnText: Color.lerp(chatBubbleOwnText, other.chatBubbleOwnText, t)!,
      chatBubbleOther: Color.lerp(chatBubbleOther, other.chatBubbleOther, t)!,
      chatBubbleOtherText: Color.lerp(chatBubbleOtherText, other.chatBubbleOtherText, t)!,
      chatNoticeBg: Color.lerp(chatNoticeBg, other.chatNoticeBg, t)!,
      chatNoticeText: Color.lerp(chatNoticeText, other.chatNoticeText, t)!,
      shimmerBase: Color.lerp(shimmerBase, other.shimmerBase, t)!,
      shimmerHighlight: Color.lerp(shimmerHighlight, other.shimmerHighlight, t)!,
      navShadow: Color.lerp(navShadow, other.navShadow, t)!,
    );
  }
}

extension InternGoThemeContext on BuildContext {
  InternGoColors get appColors =>
      Theme.of(this).extension<InternGoColors>() ?? InternGoColors.light;

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}

abstract final class InternGoTheme {
  static const fontFamily = 'BeVietnamPro';

  // Legacy static constants kept for non-context defaults; prefer context.appColors.
  static const primary = Color(0xFF0C7FF2);
  static const primaryDeep = Color(0xFF0758C9);
  static const success = Color(0xFF027A48);
  static const primarySurface = Color(0xFFEAF4FF);
  static const danger = Color(0xFFB42318);
  static const navy = Color(0xFF0B1F3A);
  static const text = Color(0xFF101828);
  static const teal = Color(0xFF0E9384);
  static const secondaryText = Color(0xFF475467);
  static const warning = Color(0xFFF79009);
  static const background = Color(0xFFF5F7FA);
  static const border = Color(0xFFE4E7EC);
  static const softSurface = Color(0xFFF2F4F7);

  static final ThemeData light = _buildTheme(InternGoColors.light);
  static final ThemeData dark = _buildTheme(InternGoColors.dark);

  static ThemeData _buildTheme(InternGoColors palette) {
    final isDark = palette.brightness == Brightness.dark;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: palette.primary,
      brightness: palette.brightness,
    ).copyWith(
      primary: palette.primary,
      onPrimary: isDark ? const Color(0xFF06162B) : Colors.white,
      primaryContainer: palette.primarySurface,
      onPrimaryContainer: palette.textHeading,
      secondary: palette.teal,
      onSecondary: isDark ? const Color(0xFF05201D) : Colors.white,
      secondaryContainer: palette.tealSurface,
      onSecondaryContainer: palette.textHeading,
      error: palette.danger,
      onError: isDark ? const Color(0xFF2B0709) : Colors.white,
      errorContainer: palette.dangerSurface,
      onErrorContainer: palette.danger,
      surface: palette.surfaceCard,
      onSurface: palette.textPrimary,
      onSurfaceVariant: palette.textSecondary,
      outline: palette.borderSubtle,
      outlineVariant: palette.borderStrong,
      surfaceContainerLowest: palette.surfaceCard,
      surfaceContainerLow: palette.surfaceElevated,
      surfaceContainerHighest: palette.surfaceMuted,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      fontFamily: fontFamily,
      extensions: <ThemeExtension<dynamic>>[palette],
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          fontFamily: fontFamily,
          fontSize: 32,
          height: 1.25,
          fontWeight: FontWeight.w700,
          color: palette.textHeading,
        ),
        headlineMedium: TextStyle(
          fontFamily: fontFamily,
          fontSize: 24,
          height: 1.33,
          fontWeight: FontWeight.w700,
          color: palette.textHeading,
        ),
        titleLarge: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          height: 1.4,
          fontWeight: FontWeight.w700,
          color: palette.textPrimary,
        ),
        titleMedium: TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          height: 1.5,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        titleSmall: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          height: 1.43,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        bodyLarge: TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          height: 1.5,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          height: 1.47,
          color: palette.textSecondary,
        ),
        bodySmall: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          height: 1.38,
          color: palette.textSecondary,
        ),
        labelLarge: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          height: 1.43,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        labelMedium: TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          height: 1.33,
          fontWeight: FontWeight.w600,
          color: palette.textSecondary,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surfaceCard,
        foregroundColor: palette.textHeading,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 64,
        iconTheme: IconThemeData(color: palette.textHeading),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          height: 1.4,
          fontWeight: FontWeight.w700,
          color: palette.textHeading,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? palette.surfaceElevated : palette.surfaceCard,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          color: palette.textSecondary,
        ),
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          color: palette.textMuted,
        ),
        prefixIconColor: palette.textSecondary,
        suffixIconColor: palette.textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.danger, width: 1.6),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          foregroundColor: palette.primary,
          side: BorderSide(
            color: palette.primary.withValues(alpha: isDark ? 0.55 : 0.35),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: palette.primary,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: palette.textSecondary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surfaceCard,
        elevation: 0,
        shadowColor: palette.navShadow,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.borderSubtle),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surfaceElevated,
        selectedColor: palette.primarySurface,
        disabledColor: palette.surfaceMuted,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: palette.textSecondary,
        ),
        side: BorderSide(color: palette.borderSubtle),
        shape: const StadiumBorder(),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? palette.primarySurface
                : palette.surfaceCard;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? palette.primary
                : palette.textSecondary;
          }),
          side: WidgetStatePropertyAll(BorderSide(color: palette.borderSubtle)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: palette.primary,
        minVerticalPadding: 10,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          height: 1.4,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          height: 1.4,
          color: palette.textSecondary,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: palette.surfaceCard,
        indicatorColor: palette.primarySurface,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(
            color: states.contains(WidgetState.selected)
                ? palette.primary
                : palette.textSecondary,
            size: 22,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? palette.primary
                : palette.textSecondary,
          );
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surfaceCard,
        modalBackgroundColor: palette.surfaceCard,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? palette.surfaceElevated : palette.textHeading,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          color: isDark ? palette.textPrimary : Colors.white,
        ),
        actionTextColor: palette.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(
        color: palette.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.primary,
        linearTrackColor: palette.primarySurface,
        circularTrackColor: palette.primarySurface,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
