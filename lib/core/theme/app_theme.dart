import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

class AppTheme {
  AppTheme._();

  /// Arabic-first type scale (Cairo). Arabic script needs a little more
  /// leading than Latin, so body text sits at ~1.6 and headings at ~1.35.
  static TextTheme get textTheme {
    final base = GoogleFonts.cairoTextTheme();
    TextStyle? s(TextStyle? t, double size, FontWeight w, double h, Color c) =>
        t?.copyWith(
          fontSize: size,
          fontWeight: w,
          height: h,
          color: c,
          letterSpacing: 0,
        );

    return base.copyWith(
      displayLarge: s(
        base.displayLarge,
        44,
        FontWeight.w700,
        1.25,
        AppColors.textPrimary,
      ),
      displayMedium: s(
        base.displayMedium,
        36,
        FontWeight.w700,
        1.25,
        AppColors.textPrimary,
      ),
      displaySmall: s(
        base.displaySmall,
        30,
        FontWeight.w700,
        1.3,
        AppColors.textPrimary,
      ),
      headlineLarge: s(
        base.headlineLarge,
        28,
        FontWeight.w700,
        1.35,
        AppColors.textPrimary,
      ),
      headlineMedium: s(
        base.headlineMedium,
        24,
        FontWeight.w700,
        1.35,
        AppColors.textPrimary,
      ),
      headlineSmall: s(
        base.headlineSmall,
        21,
        FontWeight.w600,
        1.4,
        AppColors.textPrimary,
      ),
      titleLarge: s(
        base.titleLarge,
        19,
        FontWeight.w700,
        1.45,
        AppColors.textPrimary,
      ),
      titleMedium: s(
        base.titleMedium,
        16,
        FontWeight.w600,
        1.5,
        AppColors.textPrimary,
      ),
      titleSmall: s(
        base.titleSmall,
        14,
        FontWeight.w600,
        1.5,
        AppColors.textSecondary,
      ),
      bodyLarge: s(
        base.bodyLarge,
        16,
        FontWeight.w400,
        1.65,
        AppColors.textPrimary,
      ),
      bodyMedium: s(
        base.bodyMedium,
        14,
        FontWeight.w400,
        1.6,
        AppColors.textSecondary,
      ),
      bodySmall: s(
        base.bodySmall,
        12,
        FontWeight.w400,
        1.55,
        AppColors.textLight,
      ),
      labelLarge: s(
        base.labelLarge,
        14,
        FontWeight.w600,
        1.4,
        AppColors.textPrimary,
      ),
      labelMedium: s(
        base.labelMedium,
        12,
        FontWeight.w600,
        1.4,
        AppColors.textSecondary,
      ),
      labelSmall: s(
        base.labelSmall,
        11,
        FontWeight.w500,
        1.4,
        AppColors.textLight,
      ),
    );
  }

  static ThemeData get lightTheme {
    final baseTextTheme = textTheme;
    const controlShape = RoundedRectangleBorder(
      borderRadius: AppRadius.controlRadius,
    );
    final buttonText = baseTextTheme.labelLarge?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w700,
    );
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 12);
    const buttonMinSize = Size(64, AppSpacing.buttonHeight);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: baseTextTheme.bodyMedium?.fontFamily,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkSparkle.splashFactory,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        primaryContainer: AppColors.primaryLight,
        onPrimaryContainer: AppColors.textOnPrimary,
        secondary: AppColors.gold,
        secondaryContainer: AppColors.goldLight,
        onSecondaryContainer: AppColors.onGoldContainer,
        tertiary: AppColors.emerald,
        surface: AppColors.surface,
        surfaceContainerLowest: AppColors.cardBg,
        surfaceContainerLow: AppColors.beigeLight,
        surfaceContainer: AppColors.surface,
        surfaceContainerHigh: AppColors.surfaceMuted,
        surfaceContainerHighest: AppColors.beigeDark,
        error: AppColors.error,
        onPrimary: AppColors.textOnPrimary,
        onSecondary: AppColors.textPrimary,
        onSurface: AppColors.textPrimary,
        onSurfaceVariant: AppColors.textSecondary,
        onError: AppColors.textOnPrimary,
        outline: AppColors.outlineStrong,
        outlineVariant: AppColors.outline,
        scrim: AppColors.scrim,
        surfaceTint: Colors.transparent,
      ),
      textTheme: baseTextTheme,
      iconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
      primaryIconTheme: const IconThemeData(
        color: AppColors.textOnPrimary,
        size: 22,
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        toolbarHeight: 56,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        iconTheme: const IconThemeData(
          color: AppColors.textOnPrimary,
          size: 22,
        ),
        actionsIconTheme: const IconThemeData(
          color: AppColors.textOnPrimary,
          size: 22,
        ),
        titleTextStyle: baseTextTheme.titleLarge?.copyWith(
          color: AppColors.textOnPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 19,
        ),
      ),

      cardTheme: CardThemeData(
        color: AppColors.cardBg,
        elevation: 1,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardRadius,
          side: BorderSide(color: AppColors.outline.withValues(alpha: 0.7)),
        ),
        margin: AppSpacing.cardMargin,
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          disabledBackgroundColor: AppColors.beigeDark,
          disabledForegroundColor: AppColors.textLight,
          elevation: 0,
          shadowColor: AppColors.primary.withValues(alpha: 0.3),
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: controlShape,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          disabledBackgroundColor: AppColors.beigeDark,
          disabledForegroundColor: AppColors.textLight,
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: controlShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary, width: 1.2),
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: controlShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(48, AppSpacing.minTapTarget),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: controlShape,
          textStyle: buttonText?.copyWith(fontSize: 14),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(
            AppSpacing.minTapTarget,
            AppSpacing.minTapTarget,
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 3,
        highlightElevation: 6,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardRadius),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: AppColors.primaryContainer,
          selectedForegroundColor: AppColors.onPrimaryContainer,
          foregroundColor: AppColors.textSecondary,
          side: const BorderSide(color: AppColors.outline),
          minimumSize: const Size(48, AppSpacing.minTapTarget),
          shape: controlShape,
          textStyle: baseTextTheme.labelLarge,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.cardBg,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        labelStyle: baseTextTheme.bodyMedium,
        floatingLabelStyle: baseTextTheme.bodyMedium?.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: baseTextTheme.bodyMedium?.copyWith(
          color: AppColors.textLight,
        ),
        helperStyle: baseTextTheme.bodySmall,
        errorStyle: baseTextTheme.bodySmall?.copyWith(color: AppColors.error),
        prefixIconColor: AppColors.textSecondary,
        suffixIconColor: AppColors.textSecondary,
        border: const OutlineInputBorder(
          borderRadius: AppRadius.controlRadius,
          borderSide: BorderSide(color: AppColors.beigeDark),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: AppRadius.controlRadius,
          borderSide: BorderSide(color: AppColors.beigeDark),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppRadius.controlRadius,
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: AppRadius.controlRadius,
          borderSide: BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: AppRadius.controlRadius,
          borderSide: BorderSide(color: AppColors.error, width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.controlRadius,
          borderSide: BorderSide(
            color: AppColors.beigeDark.withValues(alpha: 0.6),
          ),
        ),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        modalBackgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 8,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.sheetRadius),
        // Opt in per sheet with `showDragHandle: true`.
        dragHandleColor: AppColors.outlineStrong,
        dragHandleSize: Size(40, 4),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        titleTextStyle: baseTextTheme.titleLarge,
        contentTextStyle: baseTextTheme.bodyMedium?.copyWith(
          color: AppColors.textSecondary,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
        elevation: 4,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.controlRadius,
        ),
        contentTextStyle: baseTextTheme.bodyMedium?.copyWith(
          color: AppColors.textOnPrimary,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: AppColors.goldLight,
        closeIconColor: AppColors.textOnPrimary,
        showCloseIcon: false,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.textPrimary.withValues(alpha: 0.92),
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.sm)),
        ),
        textStyle: baseTextTheme.bodySmall?.copyWith(
          color: AppColors.textOnPrimary,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.controlRadius,
        ),
        textStyle: baseTextTheme.bodyMedium?.copyWith(
          color: AppColors.textPrimary,
        ),
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.cardBg,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textLight,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
        selectedIconTheme: const IconThemeData(size: 22),
        unselectedIconTheme: const IconThemeData(size: 22),
        selectedLabelStyle: baseTextTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 12,
          height: 1.6,
        ),
        unselectedLabelStyle: baseTextTheme.bodySmall?.copyWith(
          fontSize: 11,
          height: 1.6,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: AppColors.primaryContainer,
        indicatorShape: const RoundedRectangleBorder(
          borderRadius: AppRadius.controlRadius,
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected)
                ? AppColors.primaryDark
                : AppColors.textLight,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return baseTextTheme.labelMedium?.copyWith(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.primaryDark : AppColors.textLight,
          );
        }),
      ),
      tabBarTheme: TabBarThemeData(
        labelStyle: baseTextTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: baseTextTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w500,
        ),
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return AppColors.beigeLight;
          }
          return AppColors.cardBg;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return AppColors.beigeDark;
          if (states.contains(WidgetState.selected)) return AppColors.primary;
          return AppColors.outlineStrong;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary;
          }
          return Colors.transparent;
        }),
        checkColor: const WidgetStatePropertyAll(AppColors.textOnPrimary),
        side: const BorderSide(color: AppColors.outlineStrong, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primary;
          return AppColors.outlineStrong;
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceMuted,
        selectedColor: AppColors.primaryContainer,
        disabledColor: AppColors.beigeLight,
        checkmarkColor: AppColors.primaryDark,
        deleteIconColor: AppColors.textSecondary,
        side: const BorderSide(color: AppColors.outline),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.controlRadius,
        ),
        labelStyle: baseTextTheme.labelLarge?.copyWith(
          color: AppColors.textPrimary,
        ),
        secondaryLabelStyle: baseTextTheme.labelLarge?.copyWith(
          color: AppColors.onPrimaryContainer,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        iconTheme: const IconThemeData(size: 16, color: AppColors.primary),
        elevation: 0,
        pressElevation: 0,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 8,
        minTileHeight: 56,
        horizontalTitleGap: 12,
        iconColor: AppColors.primary,
        textColor: AppColors.textPrimary,
        selectedColor: AppColors.primaryDark,
        selectedTileColor: AppColors.primaryContainer,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.controlRadius,
        ),
        titleTextStyle: baseTextTheme.titleMedium,
        subtitleTextStyle: baseTextTheme.bodySmall?.copyWith(
          color: AppColors.textSecondary,
        ),
        leadingAndTrailingTextStyle: baseTextTheme.labelMedium,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.beigeDark,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.primaryContainer,
        circularTrackColor: Colors.transparent,
        linearMinHeight: 6,
        refreshBackgroundColor: AppColors.surface,
      ),
    );
  }
}
