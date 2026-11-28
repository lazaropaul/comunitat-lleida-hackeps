import 'package:flutter/material.dart';

import '../models/monthly_wrap.dart';
import '../state/feed_controller.dart';

/// Resum mensual en format d'històries (estil Wrapped).
/// L'ordre està pensat perquè acabi amb el millor moment (efecte pic-final).
class WrapScreen extends StatefulWidget {
  const WrapScreen({super.key, required this.controller});

  final FeedController controller;

  @override
  State<WrapScreen> createState() => _WrapScreenState();
}

class _WrapScreenState extends State<WrapScreen> {
  late final Future<MonthlyWrap> _wrap = widget.controller.monthlyWrap();
  final _pages = PageController();
  int _index = 0;
  bool _shared = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int delta, int count) {
    final next = (_index + delta).clamp(0, count - 1).toInt();
    _pages.animateToPage(next, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  Future<void> _share(MonthlyWrap wrap) async {
    await widget.controller.shareWrap(wrap);
    if (!mounted) return;
    setState(() => _shared = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Publicat al feed del teu barri')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<MonthlyWrap>(
        future: _wrap,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final slides = _slides(snap.data!);
          return SafeArea(
            child: Stack(
              children: [
                PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: slides,
                ),
                // Zones de toc com a les històries: esquerra enrere, dreta endavant.
                // Deixen lliure la part de baix per als botons de l'última diapositiva.
                Positioned.fill(
                  bottom: 140,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: () => _go(-1, slides.length),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: () => _go(1, slides.length),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: _StoryProgress(count: slides.length, index: _index),
                ),
                Positioned(
                  top: 16,
                  right: 4,
                  child: IconButton(
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _slides(MonthlyWrap w) {
    final s = w.stats;
    return [
      _Slide(
        colors: const [Color(0xFF0F766E), Color(0xFF134E4A)],
        kicker: 'El teu ${w.monthLabel}',
        big: 'Lleida',
        caption: 'Mira tot el que has fet pel teu barri aquest mes.',
      ),
      _Slide(
        colors: const [Color(0xFF1D4ED8), Color(0xFF1E3A8A)],
        kicker: 'Has deixat el cotxe a casa',
        big: '${s.busTrips} viatges',
        caption: 'La teva parada preferida: ${w.favouriteStop}',
      ),
      _Slide(
        colors: const [Color(0xFF15803D), Color(0xFF14532D)],
        kicker: 'Has reciclat',
        big: '${s.recycledKg.toStringAsFixed(1)} kg',
        caption: 'Entre bus i reciclatge, ${s.co2SavedKg.toStringAsFixed(0)} kg de CO₂ que no han arribat a l\'aire.',
      ),
      _Slide(
        colors: const [Color(0xFFB45309), Color(0xFF78350F)],
        kicker: 'Has vist el que altres no veien',
        big: '${s.reports} incidències',
        caption: '${s.resolvedReports} ja estan resoltes. La que més reportes: ${w.topCategory.label.toLowerCase()}.',
      ),
      _Slide(
        colors: const [Color(0xFFBE185D), Color(0xFF831843)],
        kicker: 'Els teus veïns t\'han donat',
        big: '${w.kudosReceived} gràcies',
        caption: 'I has mantingut una ratxa de ${w.longestStreak} dies seguits.',
      ),
      _Slide(
        colors: const [Color(0xFF6D28D9), Color(0xFF4C1D95)],
        kicker: 'A ${w.barri} ets dins del',
        big: 'Top ${w.barriTopPercent}%',
        caption: 'dels veïns més actius. ${w.barri} està fent un gran mes.',
      ),
      _FinalSlide(
        wrap: w,
        shared: _shared,
        onShare: () => _share(w),
      ),
    ];
  }
}

class _Slide extends StatelessWidget {
  const _Slide({
    required this.colors,
    required this.kicker,
    required this.big,
    required this.caption,
  });

  final List<Color> colors;
  final String kicker;
  final String big;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
      ),
      padding: const EdgeInsets.fromLTRB(28, 80, 28, 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(kicker, style: t.titleLarge?.copyWith(color: Colors.white70)),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.8, end: 1),
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) => Transform.scale(
              scale: scale,
              alignment: Alignment.centerLeft,
              child: child,
            ),
            child: Text(
              big,
              style: t.displayMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 16),
          Text(caption, style: t.titleMedium?.copyWith(color: Colors.white)),
        ],
      ),
    );
  }
}

/// Última diapositiva: l'arquetip generat per la IA i la targeta per compartir.
class _FinalSlide extends StatelessWidget {
  const _FinalSlide({required this.wrap, required this.shared, required this.onShare});

  final MonthlyWrap wrap;
  final bool shared;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      color: const Color(0xFF111827),
      padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
      child: Column(
        children: [
          Text('Aquest mes has estat...', style: t.titleMedium?.copyWith(color: Colors.white70)),
          const SizedBox(height: 16),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0F766E), Color(0xFF6D28D9)],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(wrap.archetype,
                      style: t.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Text(wrap.archetypeDescription, style: t.bodyLarge?.copyWith(color: Colors.white)),
                  const Spacer(),
                  _MiniStat(label: 'Viatges en bus', value: '${wrap.stats.busTrips}'),
                  _MiniStat(label: 'Kg reciclats', value: wrap.stats.recycledKg.toStringAsFixed(1)),
                  _MiniStat(label: 'Incidències resoltes', value: '${wrap.stats.resolvedReports}'),
                  _MiniStat(label: 'Rànquing a ${wrap.barri}', value: 'Top ${wrap.barriTopPercent}%'),
                  const SizedBox(height: 8),
                  Text('Comunitat Lleida · ${wrap.monthLabel}',
                      style: t.labelSmall?.copyWith(color: Colors.white70)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: shared ? null : onShare,
              icon: Icon(shared ? Icons.check : Icons.ios_share),
              label: Text(shared ? 'Publicat' : 'Comparteix al feed'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: Colors.white70))),
          Text(value, style: t.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _StoryProgress extends StatelessWidget {
  const _StoryProgress({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < count; i++)
          Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: i <= index ? Colors.white : Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    );
  }
}
