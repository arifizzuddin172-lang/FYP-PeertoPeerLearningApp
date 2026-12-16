import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Material 3 Expressive theme.
///
/// Expressive = vibrant tonal colour, bold type, big rounded shapes,
/// shapes that morph on press, and springy motion.
class AppTheme {
  /// Brand seed. Every colour in the app is generated from this.
  static const Color primaryColor = Color(0xFF4F46E5); // Indigo

  /// Seeds for the Offering / Seeking colour roles.
  static const Color offeringSeed = Color(0xFF10B981); // Emerald
  static const Color seekingSeed = Color(0xFFF97316); // Orange

  // ---------------------------------------------------------------------------
  // Shape scale (M3 Expressive corner tokens)
  // ---------------------------------------------------------------------------
  static const double cornerSmall = 8;
  static const double cornerMedium = 12;
  static const double cornerLarge = 16;
  static const double cornerLargeIncreased = 20;
  static const double cornerExtraLarge = 28;
  static const double cornerExtraLargeIncreased = 32;
  static const double cornerExtraExtraLarge = 48;

  static ThemeData get lightTheme => _build(Brightness.light);
  static ThemeData get darkTheme => _build(Brightness.dark);

  /// Reads '#RRGGBB' or '#AARRGGBB'. Returns [fallback] when invalid.
  static Color parseHex(String value, {Color fallback = primaryColor}) {
    final hex = value.replaceAll('#', '').trim();
    if (hex.length != 6 && hex.length != 8) return fallback;
    final parsed = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
    return parsed == null ? fallback : Color(parsed);
  }

  /// Status bar style that stays readable on top of [background]:
  /// white icons on dark colours, dark icons on light colours.
  static SystemUiOverlayStyle overlayOn(Color background) =>
      ThemeData.estimateBrightnessForColor(background) == Brightness.dark
      ? SystemUiOverlayStyle.light
      : SystemUiOverlayStyle.dark;

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
    );
    final text = _expressiveText(base.textTheme, scheme);

    // Buttons morph from a full pill to a rounded square while pressed.
    final morphShape = WidgetStateProperty.resolveWith<OutlinedBorder>(
      (states) => states.contains(WidgetState.pressed)
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(cornerLarge),
            )
          : const StadiumBorder(),
    );
    final buttonText = WidgetStatePropertyAll(
      text.labelLarge!.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
    );
    const buttonPadding = WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 24, vertical: 16),
    );
    const buttonMinSize = WidgetStatePropertyAll(Size(64, 52));

    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      extensions: [SkillTypeColors.from(brightness)],

      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge!.copyWith(fontWeight: FontWeight.w800),
      ),

      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerExtraLarge),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          shape: morphShape,
          textStyle: buttonText,
          padding: buttonPadding,
          minimumSize: buttonMinSize,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          shape: morphShape,
          textStyle: buttonText,
          padding: buttonPadding,
          minimumSize: buttonMinSize,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          shape: morphShape,
          textStyle: buttonText,
          padding: buttonPadding,
          minimumSize: buttonMinSize,
          side: WidgetStatePropertyAll(
            BorderSide(color: scheme.outlineVariant, width: 1.5),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          shape: morphShape,
          textStyle: WidgetStatePropertyAll(
            text.labelLarge!.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateProperty.resolveWith<OutlinedBorder>(
            (states) => states.contains(WidgetState.pressed)
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(cornerMedium),
                  )
                : const CircleBorder(),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(
            text.labelLarge!.copyWith(fontWeight: FontWeight.w700),
          ),
          side: WidgetStatePropertyAll(
            BorderSide(color: scheme.outlineVariant),
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 18,
        ),
        prefixIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cornerLargeIncreased),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cornerLargeIncreased),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cornerLargeIncreased),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cornerLargeIncreased),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(cornerLargeIncreased),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),

      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerMedium),
        ),
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: text.labelLarge!.copyWith(fontWeight: FontWeight.w600),
      ),

      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerHigh),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 16),
        ),
        constraints: const BoxConstraints(minHeight: 56),
        hintStyle: WidgetStatePropertyAll(
          text.bodyLarge!.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),

      navigationBarTheme: NavigationBarThemeData(
        height: 80,
        elevation: 0,
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.secondaryContainer,
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium!.copyWith(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerLarge),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerExtraLargeIncreased),
        ),
        titleTextStyle: text.headlineSmall!.copyWith(
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor: scheme.surfaceContainerLow,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(cornerExtraLargeIncreased),
          ),
        ),
      ),

      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerLarge),
        ),
      ),

      // ignore: deprecated_member_use
      progressIndicatorTheme: const ProgressIndicatorThemeData(year2023: false),
    );
  }

  /// Emphasised, heavier type for headlines and titles.
  static TextTheme _expressiveText(TextTheme t, ColorScheme scheme) {
    TextStyle? bold(TextStyle? s, FontWeight w, [double? spacing]) =>
        s?.copyWith(fontWeight: w, letterSpacing: spacing);

    return t
        .copyWith(
          displayLarge: bold(t.displayLarge, FontWeight.w800, -1.5),
          displayMedium: bold(t.displayMedium, FontWeight.w800, -1),
          displaySmall: bold(t.displaySmall, FontWeight.w800, -0.5),
          headlineLarge: bold(t.headlineLarge, FontWeight.w800, -0.5),
          headlineMedium: bold(t.headlineMedium, FontWeight.w800, -0.25),
          headlineSmall: bold(t.headlineSmall, FontWeight.w700),
          titleLarge: bold(t.titleLarge, FontWeight.w700),
          titleMedium: bold(t.titleMedium, FontWeight.w700),
          titleSmall: bold(t.titleSmall, FontWeight.w700),
          labelLarge: bold(t.labelLarge, FontWeight.w600),
        )
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
  }
}

/// Colour roles for "Offering" and "Seeking", generated from their own seeds
/// so they get proper container/on-container pairs in light and dark mode.
@immutable
class SkillTypeColors extends ThemeExtension<SkillTypeColors> {
  final Color offering;
  final Color offeringContainer;
  final Color onOfferingContainer;
  final Color seeking;
  final Color seekingContainer;
  final Color onSeekingContainer;

  const SkillTypeColors({
    required this.offering,
    required this.offeringContainer,
    required this.onOfferingContainer,
    required this.seeking,
    required this.seekingContainer,
    required this.onSeekingContainer,
  });

  factory SkillTypeColors.from(Brightness brightness) {
    final o = ColorScheme.fromSeed(
      seedColor: AppTheme.offeringSeed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
    );
    final s = ColorScheme.fromSeed(
      seedColor: AppTheme.seekingSeed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
    );
    return SkillTypeColors(
      offering: o.primary,
      offeringContainer: o.primaryContainer,
      onOfferingContainer: o.onPrimaryContainer,
      seeking: s.primary,
      seekingContainer: s.primaryContainer,
      onSeekingContainer: s.onPrimaryContainer,
    );
  }

  static SkillTypeColors of(BuildContext context) =>
      Theme.of(context).extension<SkillTypeColors>()!;

  @override
  SkillTypeColors copyWith({
    Color? offering,
    Color? offeringContainer,
    Color? onOfferingContainer,
    Color? seeking,
    Color? seekingContainer,
    Color? onSeekingContainer,
  }) {
    return SkillTypeColors(
      offering: offering ?? this.offering,
      offeringContainer: offeringContainer ?? this.offeringContainer,
      onOfferingContainer: onOfferingContainer ?? this.onOfferingContainer,
      seeking: seeking ?? this.seeking,
      seekingContainer: seekingContainer ?? this.seekingContainer,
      onSeekingContainer: onSeekingContainer ?? this.onSeekingContainer,
    );
  }

  @override
  SkillTypeColors lerp(SkillTypeColors? other, double t) {
    if (other == null) return this;
    return SkillTypeColors(
      offering: Color.lerp(offering, other.offering, t)!,
      offeringContainer: Color.lerp(
        offeringContainer,
        other.offeringContainer,
        t,
      )!,
      onOfferingContainer: Color.lerp(
        onOfferingContainer,
        other.onOfferingContainer,
        t,
      )!,
      seeking: Color.lerp(seeking, other.seeking, t)!,
      seekingContainer: Color.lerp(
        seekingContainer,
        other.seekingContainer,
        t,
      )!,
      onSeekingContainer: Color.lerp(
        onSeekingContainer,
        other.onSeekingContainer,
        t,
      )!,
    );
  }
}
