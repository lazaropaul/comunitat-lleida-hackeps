import 'package:flutter/material.dart';

import '../../../core/auth/login_prompt.dart';
import '../../../core/config.dart';
import '../../../core/locale_controller.dart';
import '../../../l10n/l10n.dart';
import '../feed_style.dart';
import '../gamification/points_engine.dart';
import '../models/post.dart';
import '../models/user_profile.dart';
import '../state/feed_controller.dart';
import '../widgets/post_card.dart';
import '../widgets/progress_header.dart';
import '../widgets/stats_card.dart';
import '../widgets/steps_card.dart';
import '../widgets/user_avatar.dart';
import 'admin_screen.dart';
import 'comments_sheet.dart';
import 'rewards_screen.dart';
import 'wrap_screen.dart';

/// Perfil d'un usuari. Si és el propi, mostra també el resum del mes
/// i el selector d'idioma; si és d'un altre, el botó de seguir.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.controller,
    required this.userId,
    this.locale,
    this.onSignOut,
    this.isStaff,
  });

  final FeedController controller;
  final String userId;

  /// Només per al perfil propi (selector d'idioma).
  final LocaleController? locale;

  /// Amb el backend, al perfil propi: tancar la sessió.
  final VoidCallback? onSignOut;

  /// Amb el backend, si té el permís de l'Ajuntament (`reports:moderate`):
  /// llavors el panell surt sense interruptor. Null = mode local, amb
  /// l'interruptor "Mode Ajuntament" de demo.
  final bool? isStaff;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  FeedController get c => widget.controller;
  UserProfile? _profile;
  List<Post>? _posts;
  bool _following = false;

  bool get _isMe => widget.userId == c.myId;

  @override
  void initState() {
    super.initState();
    _load();
    if (_isMe) c.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    if (_isMe) c.removeListener(_onControllerChanged);
    super.dispose();
  }

  UserProfile? _lastSeenUser;

  /// Només recarrega quan canvia l'usuari (punts, ratxa...), no a cada scroll del feed.
  void _onControllerChanged() {
    if (identical(c.user, _lastSeenUser)) return;
    _lastSeenUser = c.user;
    _load();
  }

  Future<void> _load() async {
    final profile = await c.profileOf(widget.userId);
    final posts = await c.postsOf(widget.userId);
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _posts = posts;
      _following = profile.isFollowedByMe;
    });
  }

  Future<void> _toggleFollow() async {
    if (!ensureSignedIn(context)) return;
    final value = !_following;
    setState(() => _following = value);
    try {
      await c.setFollow(widget.userId, value: value);
    } catch (_) {
      if (!mounted) return;
      setState(() => _following = !value);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.actionFailed)));
    }
  }

  /// Accions del perfil que necessiten compte: si falla, ho diu.
  Future<void> _act(Future<void> Function() action) async {
    if (!ensureSignedIn(context)) return;
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.actionFailed)));
      }
    }
    _load();
  }

  Widget _cityHall(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final entry = ListTile(
      leading: const Icon(Icons.dashboard_outlined, color: FeedStyle.official),
      title: Text(l.adminOpen, style: const TextStyle(fontWeight: FontWeight.w600, color: FeedStyle.official)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AdminScreen(controller: c),
      )),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        elevation: 0,
        color: theme.colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: widget.isStaff != null
            ? entry
            : ListenableBuilder(
                listenable: c,
                builder: (context, _) => Column(
                  children: [
                    SwitchListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      secondary: const Icon(Icons.account_balance_outlined),
                      title: Text(l.adminMode, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(l.adminModeSubtitle),
                      value: c.adminMode,
                      onChanged: c.setAdminMode,
                    ),
                    if (c.adminMode) entry,
                  ],
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FeedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final p = _profile;

    return Scaffold(
      appBar: AppBar(
        title: Text(p == null ? '' : '@${p.summary.username}'),
        actions: [
          if (_isMe && widget.locale != null) LanguageMenu(locale: widget.locale!),
        ],
      ),
      body: p == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  const SizedBox(height: 8),
                  Center(child: UserAvatar(user: p.summary, radius: 44)),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(p.summary.name,
                        style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  ),
                  if (p.summary.neighborhood != null)
                    Center(
                      child: Text(p.summary.neighborhood!, style: theme.textTheme.bodyMedium),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _Count(value: p.reportsCount, label: l.reportsLabel),
                      _Count(
                          value: p.followers +
                              (_following && !p.isFollowedByMe ? 1 : 0) -
                              (!_following && p.isFollowedByMe ? 1 : 0),
                          label: l.followers),
                      _Count(value: p.following, label: l.followingCount),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!_isMe)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _following
                          ? OutlinedButton.icon(
                              onPressed: _toggleFollow,
                              icon: const Icon(Icons.check),
                              label: Text(l.followingButton),
                            )
                          : FilledButton.icon(
                              onPressed: _toggleFollow,
                              icon: const Icon(Icons.person_add),
                              label: Text(l.follow),
                            ),
                    ),
                  ProgressHeader(user: p, level: Levels.progressFor(p.points)),
                  if (_isMe && c.competitive) _RankChips(controller: c),
                  if (p.weekStats != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: StatsCard(stats: p.weekStats!, title: l.myActivity),
                    ),
                  if (_isMe) StepsCard(tracker: c.steps, showMonth: true),
                  if (_isMe)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          fullscreenDialog: true,
                          builder: (_) => WrapScreen(controller: c),
                        )),
                        icon: const Icon(Icons.calendar_month),
                        label: Text(l.openWrap),
                      ),
                    ),
                  if (_isMe)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => RewardsScreen(controller: c),
                        )),
                        icon: const Icon(Icons.storefront),
                        label: ListenableBuilder(
                          listenable: c,
                          builder: (context, _) => Text(l.rewardsOpen(c.balance)),
                        ),
                      ),
                    ),
                  if (_isMe)
                    ListenableBuilder(
                      listenable: c,
                      builder: (context, _) => Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Card(
                          elevation: 0,
                          color: theme.colorScheme.surfaceContainerLow,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          child: SwitchListTile(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            secondary: const Icon(Icons.emoji_events_outlined),
                            title:
                                Text(l.competitiveMode, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(l.competitiveModeSubtitle),
                            value: c.competitive,
                            onChanged: (v) {
                              c.setCompetitive(v);
                              setState(() {});
                            },
                          ),
                        ),
                      ),
                    ),
                  // L'Ajuntament: amb el backend, només qui en té el permís.
                  if (_isMe && widget.isStaff != false) _cityHall(context),
                  if (_isMe && widget.onSignOut != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: ListTile(
                        key: const Key('sign-out'),
                        leading: const Icon(Icons.logout),
                        title: Text(l.signOut),
                        subtitle: Text(l.signedInAs(p.summary.username)),
                        onTap: widget.onSignOut,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(l.postsTitle,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  if (_posts == null)
                    const Center(child: CircularProgressIndicator())
                  else if (_posts!.isEmpty)
                    Padding(padding: const EdgeInsets.all(16), child: Text(l.noPosts))
                  else
                    for (final post in _posts!)
                      PostCard(
                        post: post,
                        myId: c.myId ?? '',
                        reportLikes: !AppConfig.useApi,
                        shareComments: !AppConfig.useApi,
                        onLike: () => _act(() => c.toggleLike(post)),
                        onConfirm: () => _act(() => c.confirmReport(post)),
                        onComments: () => showCommentsSheet(context, c, post),
                        onOpenUser: () {},
                        loadPerspectives: () => c.perspectives(post),
                      ),
                ],
              ),
            ),
    );
  }
}

/// Posició pròpia a Lleida i al barri.
class _RankChips extends StatelessWidget {
  const _RankChips({required this.controller});

  final FeedController controller;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final city = controller.cityPosition;
    final barri = controller.barriPosition;
    final name = controller.user?.summary.neighborhood ?? 'Lleida';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Wrap(
        spacing: 8,
        children: [
          if (city != null)
            Chip(avatar: const Icon(Icons.location_city, size: 18), label: Text(l.rankCity(city))),
          if (barri != null)
            Chip(
                avatar: const Icon(Icons.home_work_outlined, size: 18),
                label: Text(l.rankBarri(barri, name))),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text('$value', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class LanguageMenu extends StatelessWidget {
  const LanguageMenu({super.key, required this.locale});

  final LocaleController locale;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final current = locale.selected?.languageCode ?? 'system';
    final options = {
      'system': l.languageSystem,
      'ca': l.languageCa,
      'es': l.languageEs,
      'en': l.languageEn,
    };
    return PopupMenuButton<String>(
      tooltip: l.languageTitle,
      icon: const Icon(Icons.translate),
      initialValue: current,
      onSelected: (code) => locale.select(code == 'system' ? null : Locale(code)),
      itemBuilder: (_) => [
        for (final e in options.entries)
          CheckedPopupMenuItem(value: e.key, checked: e.key == current, child: Text(e.value)),
      ],
    );
  }
}
