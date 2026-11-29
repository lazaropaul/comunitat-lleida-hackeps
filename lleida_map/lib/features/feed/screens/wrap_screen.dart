import 'package:flutter/material.dart';
import '../../../core/auth/login_prompt.dart';
import '../feed_style.dart';

import '../../../l10n/l10n.dart';
import '../l10n_labels.dart';
import '../models/monthly_wrap.dart';
import '../state/feed_controller.dart';

/// Resum mensual en format d'històries (estil Wrapped).
/// Acaba amb el millor moment: l'arquetip i la targeta per compartir.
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
    if (!ensureSignedIn(context)) return;
    final messenger = ScaffoldMessenger.of(context);
    final toast = context.l10n.publishedToast;
    final failed = context.l10n.actionFailed;
    try {
      await widget.controller.shareWrap(wrap);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
      return;
    }
    if (!mounted) return;
    setState(() => _shared = true);
    messenger.showSnackBar(SnackBar(content: Text(toast), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<MonthlyWrap>(
        future: _wrap,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final slides = _slides(context, snap.data!);
          return SafeArea(
            child: Stack(
              children: [
                PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: slides,
                ),
                // Zones de toc com a les històries: esquerra enrere, dreta endavant.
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

  List<Widget> _slides(BuildContext context, MonthlyWrap w) {
    final l = context.l10n;
    final s = w.stats;
    final month = monthName(l, w.month);
    return [
      _Slide(
        colors: FeedStyle.wrapSlides[0],
        icon: Icons.location_city,
        kicker: l.wrapIntroKicker(month),
        big: 'Lleida',
        caption: l.wrapIntroCaption,
      ),
      _Slide(
        colors: FeedStyle.wrapSlides[1],
        icon: Icons.directions_bus,
        kicker: l.wrapBusKicker,
        big: l.wrapBusBig(s.busTrips),
        caption: l.wrapBusCaption(w.favouriteStop),
      ),
      _Slide(
        colors: FeedStyle.wrapSlides[2],
        icon: Icons.recycling,
        kicker: l.wrapRecycleKicker,
        big: '${decimal(l, s.recycledKg)} kg',
        caption: l.wrapRecycleCaption(decimal(l, s.co2SavedKg, digits: 0)),
      ),
      _Slide(
        colors: FeedStyle.wrapSlides[3],
        icon: Icons.campaign,
        kicker: l.wrapReportsKicker,
        big: l.wrapReportsBig(s.reports),
        caption: l.wrapReportsCaption(s.resolvedReports, w.topCategory.localized(l).toLowerCase()),
      ),
      _Slide(
        colors: FeedStyle.wrapSlides[4],
        icon: Icons.favorite,
        kicker: l.wrapKudosKicker,
        big: l.wrapKudosBig(w.kudosReceived),
        caption: l.wrapKudosCaption(w.longestStreak),
      ),
      _Slide(
        colors: FeedStyle.wrapSlides[5],
        icon: Icons.emoji_events,
        kicker: l.wrapRankKicker(w.neighborhood),
        big: l.wrapRankBig(w.topPercent),
        caption: l.wrapRankCaption,
      ),
      _FinalSlide(wrap: w, shared: _shared, onShare: () => _share(w)),
    ];
  }
}

class _Slide extends StatelessWidget {
  const _Slide({
    required this.colors,
    required this.icon,
    required this.kicker,
    required this.big,
    required this.caption,
  });

  final List<Color> colors;
  final IconData icon;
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
      child: Stack(
        children: [
          Positioned(
            right: -40,
            bottom: -20,
            child: Icon(icon, size: 260, color: Colors.white.withAlpha(20)),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(kicker, style: t.titleLarge?.copyWith(color: Colors.white70)),
              const SizedBox(height: 12),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.7, end: 1),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, alignment: Alignment.centerLeft, child: child),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(big,
                      style: t.displayLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(height: 16),
              Text(caption, style: t.titleMedium?.copyWith(color: Colors.white)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Última diapositiva: l'arquetip (IA) i la targeta per compartir.
class _FinalSlide extends StatelessWidget {
  const _FinalSlide({required this.wrap, required this.shared, required this.onShare});

  final MonthlyWrap wrap;
  final bool shared;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context).textTheme;
    return Container(
      color: const Color(0xFF101418),
      padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
      child: Column(
        children: [
          Text(l.wrapFinalKicker, style: t.titleMedium?.copyWith(color: Colors.white70)),
          const SizedBox(height: 16),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: FeedStyle.wrapCardColors,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.workspace_premium, color: Color(0xFFFFD54F), size: 32),
                  const SizedBox(height: 8),
                  Text(wrap.archetype,
                      style: t.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 12),
                  Text(wrap.archetypeDescription, style: t.bodyLarge?.copyWith(color: Colors.white)),
                  const Spacer(),
                  _MiniStat(label: l.wrapStatBus, value: '${wrap.stats.busTrips}'),
                  _MiniStat(label: l.wrapStatRecycled, value: decimal(l, wrap.stats.recycledKg)),
                  _MiniStat(label: l.wrapStatResolved, value: '${wrap.stats.resolvedReports}'),
                  _MiniStat(label: l.wrapStatRank(wrap.neighborhood), value: l.wrapRankBig(wrap.topPercent)),
                  const SizedBox(height: 8),
                  Text(l.wrapFooter(monthName(l, wrap.month)),
                      style: t.labelSmall?.copyWith(color: Colors.white70)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: shared ? null : onShare,
              icon: Icon(shared ? Icons.check : Icons.ios_share),
              label: Text(shared ? l.published : l.wrapShare),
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
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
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
