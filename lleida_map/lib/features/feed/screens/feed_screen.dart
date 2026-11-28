import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../models/incident.dart';
import '../data/feed_repository.dart';
import '../feed_style.dart';
import '../models/post.dart';
import '../state/feed_controller.dart';
import '../widgets/daily_challenge_card.dart';
import '../widgets/steps_card.dart';
import '../widgets/post_card.dart';
import '../widgets/progress_header.dart';
import '../widgets/rankings_card.dart';
import '../widgets/stories_row.dart';
import 'comments_sheet.dart';
import 'log_action_sheet.dart';
import 'profile_screen.dart';
import 'wrap_screen.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({
    super.key,
    required this.controller,
    this.onOpenMap,
    this.onOpenMyProfile,
    this.onReportIncident,
  });

  final FeedController controller;

  /// Salta a la pestanya del mapa.
  final void Function(Incident incident)? onOpenMap;
  final VoidCallback? onOpenMyProfile;

  /// Obre el formulari d'incidència (el posa l'AppShell, que té el repositori del mapa).
  final VoidCallback? onReportIncident;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  FeedController get c => widget.controller;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Scroll infinit: carrega més quan queden ~2 pantalles per arribar al final.
  void _onScroll() {
    final pos = _scroll.position;
    if (pos.pixels > pos.maxScrollExtent - pos.viewportDimension * 2) c.loadMore();
  }

  void _openUser(String userId) {
    if (userId == c.myId) {
      widget.onOpenMyProfile?.call();
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ProfileScreen(controller: c, userId: userId),
    ));
  }

  void _openWrap() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => WrapScreen(controller: c),
    ));
  }

  void _logAction() => showLogActionSheet(context, c, onReportIncident: widget.onReportIncident);

  @override
  Widget build(BuildContext context) => FeedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Scaffold(
      floatingActionButton: GradientPillButton(
        icon: Icons.add_rounded,
        label: l.logAction,
        onPressed: _logAction,
      ),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (c.user == null) {
            if (c.error != null) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l.feedError),
                    TextButton(onPressed: c.load, child: Text(l.retry)),
                  ],
                ),
              );
            }
            return const Center(child: CircularProgressIndicator());
          }
          return RefreshIndicator(
            onRefresh: c.load,
            child: CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverAppBar(
                  floating: true,
                  toolbarHeight: 72,
                  titleSpacing: 20,
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.greeting(c.user!.summary.name.split(' ').first),
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      Text(l.feedTitle, style: theme.textTheme.headlineSmall),
                    ],
                  ),
                  actions: [
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: GradientPillButton(
                        compact: true,
                        icon: Icons.calendar_month,
                        label: l.yourMonth,
                        onPressed: _openWrap,
                        gradient: const LinearGradient(colors: [FeedStyle.accent, Color(0xFFFF9A3C)]),
                      ),
                    ),
                  ],
                ),
                SliverToBoxAdapter(
                  child: StoriesRow(
                    me: c.user!.summary,
                    people: [
                      for (final n in c.cityRanking)
                        if (n.user.id != c.myId) n.user,
                    ],
                    onAdd: _logAction,
                    onOpenUser: _openUser,
                  ),
                ),
                SliverToBoxAdapter(
                  child: ProgressHeader(user: c.user!, level: c.level!, onTap: widget.onOpenMyProfile),
                ),
                if (c.streakAtRisk)
                  SliverToBoxAdapter(
                    child: StreakAtRiskBanner(
                      days: c.user!.streakDays,
                      onAct: _logAction,
                    ),
                  ),
                if (c.challenge != null)
                  SliverToBoxAdapter(child: DailyChallengeCard(challenge: c.challenge!)),
                SliverToBoxAdapter(child: StepsCard(tracker: c.steps)),
                SliverToBoxAdapter(child: _ScopeBar(controller: c)),
                ..._postSlivers(context),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                    child: Center(
                      child: c.loadingMore || (c.loading && c.posts.isEmpty)
                          ? const CircularProgressIndicator()
                          : (c.posts.isEmpty ? Text(_emptyText(l)) : const SizedBox.shrink()),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _emptyText(AppLocalizations l) => c.scope == FeedScope.following ? l.emptyFollowing : l.emptyFeed;

  /// Posts amb els rànquings intercalats després del tercer.
  List<Widget> _postSlivers(BuildContext context) {
    final posts = c.posts;
    Widget card(Post p) => PostCard(
          key: ValueKey(p.id),
          post: p,
          myId: c.myId!,
          onLike: () => c.toggleLike(p),
          onConfirm: () => c.confirmReport(p),
          onComments: () => showCommentsSheet(context, c, p),
          onOpenUser: () => _openUser(p.author.id),
          onOpenMap: widget.onOpenMap,
        );

    const split = 3;
    final first = posts.take(split).toList();
    final rest = posts.skip(split).toList();

    return [
      SliverList.builder(itemCount: first.length, itemBuilder: (_, i) => card(first[i])),
      if (posts.length >= split && c.competitive)
        SliverToBoxAdapter(
          child: RankingsCard(
            city: c.cityRanking,
            neighbours: c.neighbourRanking,
            barris: c.barriRanking,
            myId: c.myId!,
            myBarri: c.user!.summary.neighborhood ?? 'Lleida',
            onOpenUser: _openUser,
          ),
        ),
      SliverList.builder(itemCount: rest.length, itemBuilder: (_, i) => card(rest[i])),
    ];
  }
}

class _ScopeBar extends StatelessWidget {
  const _ScopeBar({required this.controller});

  final FeedController controller;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final labels = {
      FeedScope.explore: (l.scopeExplore, Icons.explore_outlined),
      FeedScope.following: (l.scopeFollowing, Icons.people_outline),
      FeedScope.neighborhood: (l.scopeNeighborhood, Icons.home_work_outlined),
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(
        children: [
          for (final MapEntry(key: scope, value: (label, icon)) in labels.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _Pill(
                icon: icon,
                label: label,
                selected: controller.scope == scope,
                onTap: () => controller.setScope(scope),
              ),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : FeedStyle.ink;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: selected ? FeedStyle.ink : Colors.white,
        borderRadius: BorderRadius.circular(40),
        boxShadow: selected ? null : FeedStyle.shadow(0.6),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(40),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
