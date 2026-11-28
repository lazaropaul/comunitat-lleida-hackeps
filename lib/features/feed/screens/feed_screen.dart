import 'package:flutter/material.dart';

import '../data/feed_repository.dart';
import '../models/post.dart';
import '../state/feed_controller.dart';
import '../widgets/barri_ranking_card.dart';
import '../widgets/daily_challenge_card.dart';
import '../widgets/post_card.dart';
import '../widgets/progress_header.dart';
import 'share_stats_sheet.dart';
import 'wrap_screen.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key, required this.controller, this.onOpenMap});

  final FeedController controller;

  /// Callback per saltar a la pestanya del mapa centrada en un punt.
  final void Function(PostLocation location)? onOpenMap;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  FeedController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.rewards.addListener(_showReward);
    if (c.user == null) c.load();
  }

  @override
  void dispose() {
    c.rewards.removeListener(_showReward);
    super.dispose();
  }

  void _showReward() {
    final event = c.rewards.value;
    if (event == null || !mounted) return;
    final r = event.result;

    final lines = <String>[
      '+${r.total} punts · ${r.action.label}',
      if (r.isSurprise) 'Bonus sorpresa: +${r.surpriseBonus}!',
      if (r.streakBonus > 0) 'Bonus de ratxa: +${r.streakBonus}',
      if (event.challengeCompleted) 'Repte del dia completat!',
      if (event.levelUp != null) 'Has pujat de nivell: ${event.levelUp!.name}',
    ];

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        content: Text(lines.join('\n')),
      ));
  }

  Future<void> _openShareSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ShareStatsSheet(controller: c),
    );
  }

  void _openWrap() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => WrapScreen(controller: c),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openShareSheet,
        icon: const Icon(Icons.ios_share),
        label: const Text('Comparteix la setmana'),
      ),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (c.loading && c.user == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (c.error != null && c.user == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(c.error!),
                  TextButton(onPressed: c.load, child: const Text('Torna-ho a provar')),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: c.load,
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  floating: true,
                  title: const Text('El meu barri'),
                  actions: [
                    IconButton(
                      tooltip: 'El teu mes',
                      onPressed: _openWrap,
                      icon: const Icon(Icons.auto_awesome),
                    ),
                  ],
                ),
                SliverToBoxAdapter(child: ProgressHeader(user: c.user!, level: c.level!)),
                if (c.challenge != null)
                  SliverToBoxAdapter(child: DailyChallengeCard(challenge: c.challenge!)),
                SliverToBoxAdapter(child: _FilterBar(controller: c)),
                ..._postSlivers(),
                const SliverToBoxAdapter(child: _CaughtUp()),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Llista de posts amb el rànquing de barris intercalat després del tercer.
  List<Widget> _postSlivers() {
    final posts = c.posts;
    final myId = c.user!.summary.id;
    Widget card(Post p) => PostCard(
          post: p,
          isMine: p.author.id == myId,
          onKudos: () => c.toggleKudos(p),
          onConfirm: () => c.confirmReport(p),
          onOpenMap: widget.onOpenMap,
        );

    const split = 3;
    final first = posts.take(split).toList();
    final rest = posts.skip(split).toList();

    return [
      SliverList.builder(itemCount: first.length, itemBuilder: (_, i) => card(first[i])),
      if (c.filter == FeedFilter.all)
        SliverToBoxAdapter(
          child: BarriRankingCard(ranking: c.ranking, myBarri: c.user!.summary.barri),
        ),
      SliverList.builder(itemCount: rest.length, itemBuilder: (_, i) => card(rest[i])),
    ];
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.controller});

  final FeedController controller;

  static const _labels = {
    FeedFilter.all: 'Tot',
    FeedFilter.reports: 'Incidències',
    FeedFilter.achievements: 'Fites i stats',
  };

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          for (final entry in _labels.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(entry.value),
                selected: controller.filter == entry.key,
                onSelected: (_) => controller.setFilter(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

/// Final del feed. No hi ha scroll infinit a propòsit.
class _CaughtUp extends StatelessWidget {
  const _CaughtUp();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 100),
      child: Column(
        children: [
          Icon(Icons.check_circle_outline, color: theme.colorScheme.primary, size: 32),
          const SizedBox(height: 8),
          Text('Ja estàs al dia', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Surt a fer barri: cada viatge en bus i cada reciclatge també compten.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
