import 'package:flutter/material.dart';

/// Estil visual del feed i del perfil. Es basa en el tema de l'app (verd de
/// Miriam) però amb fons neutre, targetes blanques flotants i botons en píndola.
class FeedStyle {
  static const brandDark = Color(0xFF0B5D3B);
  static const brand = Color(0xFF13A06B);
  static const brandLight = Color(0xFF7BE0B0);
  static const accent = Color(0xFFFF6B4A);
  static const background = Color(0xFFF3F5F2);
  static const ink = Color(0xFF14211B);

  /// Color propi de l'Ajuntament: les respostes oficials es reconeixen d'un cop d'ull.
  static const official = Color(0xFF1F4FA0);
  static const officialLight = Color(0xFFE9F0FC);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandDark, brand],
  );

  /// Botons de recompensa ("El teu mes", ratxa).
  static const accentGradient = LinearGradient(colors: [accent, Color(0xFFFF9A3C)]);

  /// Targeta d'estadístiques i resum compartit.
  static const statsColors = [Color(0xFF1B5E20), Color(0xFF00695C)];
  static const wrapCardColors = [Color(0xFF1B5E20), Color(0xFF4A148C)];

  /// Avís de punts: normal i amb bonus sorpresa o pujada de nivell.
  static const rewardColors = [Color(0xFF2E7D32), Color(0xFF00897B)];
  static const rewardSpecialColors = [Color(0xFFFF8F00), Color(0xFFD81B60)];

  /// Pestanya activa de la barra inferior.
  static const navIndicator = Color(0xFFD8F5E7);

  /// Fons de cada diapositiva del Wrap, en ordre.
  static const wrapSlides = [
    [Color(0xFF1B5E20), Color(0xFF004D40)],
    [Color(0xFFC62828), Color(0xFF6A1B1A)],
    [Color(0xFF2E7D32), Color(0xFF1B5E20)],
    [Color(0xFFEF6C00), Color(0xFF8D3B00)],
    [Color(0xFFAD1457), Color(0xFF560027)],
    [Color(0xFF6A1B9A), Color(0xFF311B92)],
  ];

  static const storyGradient = SweepGradient(
    colors: [accent, Color(0xFFFFC14A), brand, Color(0xFF2AA7E0), accent],
  );

  static List<BoxShadow> shadow([double strength = 1]) => [
        BoxShadow(
          color: const Color(0xFF0B2A1C).withAlpha((14 * strength).round()),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: const Color(0xFF0B2A1C).withAlpha((8 * strength).round()),
          blurRadius: 4,
          offset: const Offset(0, 1),
        ),
      ];

  static BoxDecoration card({Color color = Colors.white, double radius = 24}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow(),
      );

  static ThemeData theme(ThemeData base) {
    final scheme = base.colorScheme.copyWith(
      primary: brand,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFD8F5E7),
      onPrimaryContainer: brandDark,
      surface: Colors.white,
      onSurface: ink,
      surfaceContainerLow: const Color(0xFFF7F9F6),
      surfaceContainerHigh: const Color(0xFFEDF1EC),
    );
    final text = base.textTheme.apply(bodyColor: ink, displayColor: ink);
    const stadium = StadiumBorder();
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      textTheme: text.copyWith(
        headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2),
      ),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      cardTheme: base.cardTheme.copyWith(color: Colors.white, surfaceTintColor: Colors.transparent),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: stadium,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: stadium, padding: const EdgeInsets.symmetric(vertical: 14)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: brandDark,
          selectedForegroundColor: Colors.white,
          side: BorderSide(color: Colors.black.withAlpha(20)),
          visualDensity: VisualDensity.compact,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        backgroundColor: Colors.white,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
    );
  }
}

/// Aplica [FeedStyle.theme] a un subarbre.
class FeedTheme extends StatelessWidget {
  const FeedTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(data: FeedStyle.theme(Theme.of(context)), child: child);
}

/// Botó en píndola amb degradat (acció principal).
class GradientPillButton extends StatelessWidget {
  const GradientPillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.gradient = FeedStyle.brandGradient,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Gradient gradient;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(40),
        boxShadow: compact ? null : FeedStyle.shadow(2.5),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(40),
          onTap: onPressed,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 22, vertical: compact ? 8 : 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white, size: compact ? 18 : 22),
                const SizedBox(width: 8),
                Text(label,
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700, fontSize: compact ? 13 : 15)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
