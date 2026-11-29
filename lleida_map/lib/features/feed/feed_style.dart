import 'package:flutter/material.dart';

/// Estil visual del feed i del perfil. Es basa en el tema de l'app (verd de
/// Miriam) però amb fons neutre, targetes blanques flotants i botons en píndola.
class FeedStyle {
  // Paleta "Sàlvia i préssec": verd sàlvia amb el préssec de l'Horta.
  static const brandDark = Color(0xFF33483D);
  static const brand = Color(0xFF6F9580);
  static const brandLight = Color(0xFFA9C7B5);
  static const tint = Color(0xFFE3ECE5);
  static const accent = Color(0xFFF2B9A0);
  static const onAccent = Color(0xFF4A2A1F);
  static const background = Color(0xFFF6F6F3);
  static const ink = Color(0xFF1F2723);

  /// Color propi de l'Ajuntament: les respostes oficials es reconeixen d'un cop d'ull.
  static const official = Color(0xFF4F6A96);
  static const officialLight = Color(0xFFEAEFF6);

  /// Vermell de la Paeria, només per a la marca.
  static const paeriaRed = Color(0xFFE30613);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandDark, Color(0xFF4E6E60)],
  );

  /// Targeta principal del feed: clara, de sàlvia a préssec.
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [tint, Color(0xFFFBE3D7)],
  );

  /// Botons de recompensa ("El teu mes", ratxa). El text va en [onAccent].
  static const accentGradient = LinearGradient(colors: [Color(0xFFF6CDB9), accent]);

  /// Targeta d'estadístiques i resum compartit.
  static const statsColors = [brandDark, Color(0xFF4E6E60)];
  static const wrapCardColors = [brandDark, Color(0xFF5B6E8F)];

  /// Avís de punts: normal i amb bonus sorpresa o pujada de nivell.
  static const rewardColors = [Color(0xFF4E6E60), brand];
  static const rewardSpecialColors = [Color(0xFFD98C6E), Color(0xFFB9707C)];

  /// Pestanya activa de la barra inferior.
  static const navIndicator = tint;

  /// Fons de cada diapositiva del Wrap, en ordre.
  static const wrapSlides = [
    [brandDark, Color(0xFF4E6E60)],
    [Color(0xFFB5654F), Color(0xFF7A3F33)],
    [Color(0xFF5E8570), brandDark],
    [Color(0xFFC98A5E), Color(0xFF7D5233)],
    [Color(0xFFA66B7A), Color(0xFF5E3A45)],
    [official, Color(0xFF33405E)],
  ];

  static const storyGradient = SweepGradient(
    colors: [accent, Color(0xFFF1D58A), brand, Color(0xFF8FB0C9), accent],
  );

  static List<BoxShadow> shadow([double strength = 1]) => [
        BoxShadow(
          color: const Color(0xFF1F2A24).withAlpha((14 * strength).round()),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: const Color(0xFF1F2A24).withAlpha((8 * strength).round()),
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
      primaryContainer: tint,
      onPrimaryContainer: brandDark,
      surface: Colors.white,
      onSurface: ink,
      surfaceContainerLow: const Color(0xFFF9F9F6),
      surfaceContainerHigh: const Color(0xFFECEFEA),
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
    this.foreground = Colors.white,
  });

  final IconData icon;
  final Color foreground;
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
                Icon(icon, color: foreground, size: compact ? 18 : 22),
                const SizedBox(width: 8),
                Text(label,
                    style: TextStyle(
                        color: foreground, fontWeight: FontWeight.w700, fontSize: compact ? 13 : 15)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Emblema de la Paeria amb el nom de l'Ajuntament, per a les capçaleres.
class PaeriaBrand extends StatelessWidget {
  const PaeriaBrand({super.key, this.title, this.compact = false});

  /// Text gran sota "Ajuntament de Lleida" (si n'hi ha).
  final String? title;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = compact ? 30.0 : 38.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset('assets/brand/paeria_emblem.png', width: size, height: size, semanticLabel: 'La Paeria'),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AJUNTAMENT DE LLEIDA',
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: FeedStyle.paeriaRed,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  fontSize: 10,
                ),
              ),
              if (title != null)
                Text(title!,
                    overflow: TextOverflow.ellipsis,
                    style: (compact ? theme.textTheme.titleMedium : theme.textTheme.headlineSmall)
                        ?.copyWith(fontWeight: FontWeight.w800, color: FeedStyle.ink)),
            ],
          ),
        ),
      ],
    );
  }
}
