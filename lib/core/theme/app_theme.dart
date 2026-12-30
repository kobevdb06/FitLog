import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/tab_press.dart';
import 'app_colors.dart';
import 'app_spacing.dart';
import 'field_border.dart';
import 'app_motion.dart';

/// Builds the light and dark [ThemeData]. Dark is the default.
abstract final class AppTheme {
  /// Geist, from assets/fonts: the app works offline, so the font is in it.
  static const fontFamily = 'Geist';

  /// Each made once. A new one is never equal to the last, so every rebuild
  /// of the app's root made Flutter fade to the same theme for 200 ms, and
  /// all five tabs rebuilt in every frame of it (DECISIONS 364).
  static final ThemeData dark = _build(Brightness.dark);
  static final ThemeData light = _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    final background = isDark
        ? AppColors.darkBackground
        : AppColors.lightBackground;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final surfaceHigh = isDark
        ? AppColors.darkSurfaceHigh
        : AppColors.lightSurfaceHigh;
    final outline = isDark ? AppColors.darkOutline : AppColors.lightOutline;
    final onSurface = isDark
        ? AppColors.darkOnSurface
        : AppColors.lightOnSurface;
    final onSurfaceMuted = isDark
        ? AppColors.darkOnSurfaceMuted
        : AppColors.lightOnSurfaceMuted;
    // In light mode the darker accent, green, amber and red, which read on
    // white; in the dark the bright ones (DECISIONS 305).
    final accent = isDark ? AppColors.accent : AppColors.lightAccent;
    final edge = isDark ? AppColors.darkEdge : AppColors.lightEdge;
    final track = isDark ? AppColors.darkTrack : AppColors.lightTrack;
    final success = isDark ? AppColors.success : AppColors.lightSuccess;
    final onAccent = isDark ? AppColors.darkBackground : Colors.white;
    final tint = isDark ? AppColors.accentTint : AppColors.lightAccentTint;
    final onTint = isDark
        ? AppColors.onAccentTint
        : AppColors.lightOnAccentTint;
    // A menu floats over cards: in the dark a step lighter than they are, in
    // the light the same white with a shadow under it.
    final menu = isDark ? surfaceHigh : surface;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: tint,
      onPrimaryContainer: onTint,
      secondary: accent,
      onSecondary: onAccent,
      secondaryContainer: surfaceHigh,
      onSecondaryContainer: onSurface,
      tertiary: isDark ? AppColors.record : AppColors.lightRecord,
      onTertiary: isDark ? Colors.black : Colors.white,
      error: isDark ? AppColors.danger : AppColors.lightDanger,
      onError: isDark ? AppColors.darkBackground : Colors.white,
      surface: surface,
      onSurface: onSurface,
      surfaceContainerHighest: surfaceHigh,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainer: surface,
      surfaceContainerLow: background,
      surfaceContainerLowest: background,
      onSurfaceVariant: onSurfaceMuted,
      outline: outline,
      outlineVariant: outline,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: background,
      // Rows that end in a chevron pointing right should open something that
      // comes from the right. Android's own default is a zoom, which says
      // nothing about direction and leaves the arrow meaning nothing.
      //
      // One place rather than per route: every list in the app - routines,
      // the catalogue, your history, the settings - is the same gesture, and
      // they would drift apart if each one decided for itself. The screens
      // that rise from the bottom carry their own page and are untouched by
      // this.
      //
      // With less motion asked for in Android's settings, a page just
      // appears: that was respected in two places only (DECISIONS 293).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FromTheRight(),
          TargetPlatform.iOS: _FromTheRight(),
          TargetPlatform.macOS: _FromTheRight(),
        },
      ),
    );

    final text = _textTheme(base.textTheme, onSurface);

    return base.copyWith(
      textTheme: text,
      primaryTextTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 1,
        shadowColor: const Color(0x331B2130),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
      ),
      dividerTheme: DividerThemeData(color: outline, space: 1, thickness: 1),
      expansionTileTheme: const ExpansionTileThemeData(
        expansionAnimationStyle: AppMotion.unfold,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: menu,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.6 : 0.3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        ),
        labelTextStyle: WidgetStatePropertyAll(text.bodyLarge),
        iconColor: onSurfaceMuted,
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(menu),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
            ),
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: onSurfaceMuted,
        titleTextStyle: text.bodyLarge,
        subtitleTextStyle: text.bodySmall?.copyWith(color: onSurfaceMuted),
        minVerticalPadding: AppSpacing.md,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      ),
      // One with the page: a thin line above it (in the shell), no slab and
      // no blob behind the tab you are on.
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        elevation: 0,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected)
                ? (isDark ? onSurface : accent)
                : onSurfaceMuted,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? (isDark ? onSurface : accent)
                : onSurfaceMuted,
          ),
        ),
      ),
      // The one main action: a pill in the colour of the text.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: onSurface,
          foregroundColor: background,
          disabledBackgroundColor: surfaceHigh,
          disabledForegroundColor: onSurfaceMuted,
          minimumSize: const Size(0, AppSpacing.mainButton),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          textStyle: text.labelLarge,
          shape: const StadiumBorder(),
        ),
      ),
      // The quiet one next to it: the same pill, a step above the page.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.minTouch),
          backgroundColor: surfaceHigh,
          foregroundColor: onSurface,
          disabledForegroundColor: onSurfaceMuted,
          side: BorderSide.none,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          textStyle: text.labelLarge,
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.minTouch),
          foregroundColor: accent,
          textStyle: text.labelLarge,
          shape: const StadiumBorder(),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: onSurface,
        foregroundColor: background,
        elevation: 2,
        highlightElevation: 2,
        shape: const StadiumBorder(),
        extendedTextStyle: text.labelLarge,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size(0, AppSpacing.minTouch),
          ),
          side: const WidgetStatePropertyAll(BorderSide.none),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? onSurface : surfaceHigh,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) =>
                s.contains(WidgetState.selected) ? background : onSurfaceMuted,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceHigh,
        selectedColor: onSurface,
        checkmarkColor: background,
        side: BorderSide.none,
        labelStyle: text.labelMedium?.copyWith(
          color: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected) ? background : onSurface,
          ),
        ),
        secondaryLabelStyle: text.labelMedium?.copyWith(color: background),
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: fields(
        fill: surface,
        hint: text.bodyMedium?.copyWith(color: onSurfaceMuted),
        shadows: isDark ? const [] : AppColors.cardShadow,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: track,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusXl),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium?.copyWith(color: onSurfaceMuted),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        ),
      ),
      // Its height is fixed, for buttons of Material's own size.
      timePickerTheme: TimePickerThemeData(
        backgroundColor: surface,
        cancelButtonStyle: _pickerButton(accent, text),
        confirmButtonStyle: _pickerButton(accent, text),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? surfaceHigh : onSurface,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: AppColors.darkOnSurface,
        ),
        actionTextColor: AppColors.accent,
        closeIconColor: AppColors.darkOnSurfaceMuted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: track,
        linearMinHeight: 5,
        borderRadius: BorderRadius.circular(3),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 10,
        activeTrackColor: onSurface,
        inactiveTrackColor: track,
        thumbColor: onSurface,
        overlayColor: onSurface.withValues(alpha: 0.10),
        activeTickMarkColor: background,
        inactiveTickMarkColor: onSurfaceMuted,
        // No dots for the steps: the number above it says where you are.
        tickMarkShape: SliderTickMarkShape.noTickMark,
        trackShape: const _LevelTrack(),
        thumbShape: _RingThumb(ring: surface),
        valueIndicatorColor: onSurface,
        valueIndicatorTextStyle: text.labelLarge?.copyWith(color: background),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? background : onSurfaceMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? onSurface : surfaceHigh,
        ),
        // Off, it was 1.1:1 against the card (DECISIONS 305).
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? onSurface : edge,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: edge, width: 2),
        fillColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? success : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(isDark ? background : Colors.white),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? onSurface : edge,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: onSurface,
        unselectedLabelColor: onSurfaceMuted,
        indicatorColor: onSurface,
        dividerColor: outline,
        overlayColor: tabOverlay(onSurface),
        splashFactory: NoSplash.splashFactory,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge?.copyWith(
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  static ButtonStyle _pickerButton(Color accent, TextTheme text) =>
      TextButton.styleFrom(
        foregroundColor: accent,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        textStyle: text.labelLarge?.copyWith(fontSize: 13),
      );

  /// Every number in this app is rendered with tabular figures so that columns
  /// do not dance while the user types.
  static const _tabular = [FontFeature.tabularFigures()];

  /// How a field looks on a plane of [fill]: with room for its name, small
  /// above what you type, blue while you do and red when something is wrong.
  static InputDecorationTheme fields({
    required Color fill,
    required TextStyle? hint,
    List<BoxShadow> shadows = const [],
    TextStyle? name,
  }) {
    final border = FieldBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      shadows: shadows,
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: fill,
      hoverColor: Colors.transparent,
      hintStyle: hint,
      floatingLabelStyle: name,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 10,
      ),
      border: border,
      enabledBorder: border,
      focusedBorder: border,
      disabledBorder: border,
      errorBorder: border,
      focusedErrorBorder: border,
    );
  }

  static TextTheme _textTheme(TextTheme base, Color onSurface) {
    return base
        .copyWith(
          // Titles are calm, not bold: large, medium weight, a little tighter.
          displayLarge: base.displayLarge?.copyWith(
            fontSize: 57,
            fontWeight: FontWeight.w500,
            letterSpacing: -2,
            height: 1,
            fontFeatures: _tabular,
          ),
          displayMedium: base.displayMedium?.copyWith(
            fontSize: 45,
            fontWeight: FontWeight.w500,
            letterSpacing: -1.6,
            height: 1.05,
            fontFeatures: _tabular,
          ),
          displaySmall: base.displaySmall?.copyWith(
            fontSize: 38,
            fontWeight: FontWeight.w500,
            letterSpacing: -1.2,
            height: 1.1,
            fontFeatures: _tabular,
          ),
          headlineLarge: base.headlineLarge?.copyWith(
            fontSize: 34,
            fontWeight: FontWeight.w500,
            letterSpacing: -1.1,
            height: 1.12,
            fontFeatures: _tabular,
          ),
          headlineMedium: base.headlineMedium?.copyWith(
            fontSize: 30,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.8,
            height: 1.15,
            fontFeatures: _tabular,
          ),
          headlineSmall: base.headlineSmall?.copyWith(
            fontSize: 24,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.6,
            height: 1.2,
            fontFeatures: _tabular,
          ),
          titleLarge: base.titleLarge?.copyWith(
            fontSize: 22,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.5,
            height: 1.25,
            fontFeatures: _tabular,
          ),
          titleMedium: base.titleMedium?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            height: 1.35,
            fontFeatures: _tabular,
          ),
          titleSmall: base.titleSmall?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
            height: 1.35,
            fontFeatures: _tabular,
          ),
          bodyLarge: base.bodyLarge?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            letterSpacing: 0,
            height: 1.4,
            fontFeatures: _tabular,
          ),
          bodyMedium: base.bodyMedium?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            letterSpacing: 0,
            height: 1.4,
            fontFeatures: _tabular,
          ),
          bodySmall: base.bodySmall?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            letterSpacing: 0,
            height: 1.35,
            fontFeatures: _tabular,
          ),
          labelLarge: base.labelLarge?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0,
            height: 1.3,
            fontFeatures: _tabular,
          ),
          labelMedium: base.labelMedium?.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            letterSpacing: 0,
            height: 1.3,
            fontFeatures: _tabular,
          ),
          labelSmall: base.labelSmall?.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            letterSpacing: 0,
            height: 1.3,
            fontFeatures: _tabular,
          ),
        )
        .apply(bodyColor: onSurface, displayColor: onSurface);
  }
}

/// From the right, as a chevron says - or, with less motion asked for, no
/// movement at all.
class _FromTheRight extends PageTransitionsBuilder {
  const _FromTheRight();

  static const _slide = CupertinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return _slide.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}

/// The track of a slider: the same height all the way, as round as it is
/// high. Material's own makes the filled half two pixels fatter.
class _LevelTrack extends RoundedRectSliderTrackShape {
  const _LevelTrack();

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 0,
  }) => super.paint(
    context,
    offset,
    parentBox: parentBox,
    sliderTheme: sliderTheme,
    enableAnimation: enableAnimation,
    textDirection: textDirection,
    thumbCenter: thumbCenter,
    secondaryOffset: secondaryOffset,
    isDiscrete: isDiscrete,
    isEnabled: isEnabled,
    additionalActiveTrackHeight: 0,
  );
}

/// The knob of a slider: a dot in the colour of the track, cut loose from it
/// by a ring in the colour of the card it sits on.
class _RingThumb extends SliderComponentShape {
  const _RingThumb({required this.ring});

  final Color ring;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(16);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final colour = ColorTween(
      begin: sliderTheme.disabledThumbColor,
      end: sliderTheme.thumbColor,
    ).evaluate(enableAnimation);
    context.canvas
      ..drawCircle(center, 16, Paint()..color = ring)
      ..drawCircle(center, 12, Paint()..color = colour!);
  }
}
