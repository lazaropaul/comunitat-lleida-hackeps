import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/feed_repository.dart';
import '../gamification/points_engine.dart';
import '../models/barri_flow.dart';
import '../models/civic_action.dart';
import '../models/monthly_wrap.dart';
import '../models/official_update.dart';
import '../models/post.dart';
import '../models/reward.dart';
import '../models/user_profile.dart';
import 'step_tracker.dart';

/// Esdeveniment de recompensa que la UI mostra al moment.
class RewardEvent {
  const RewardEvent(this.result, {this.levelUp, this.challengeBonus = 0});

  final RewardResult result;
  final Level? levelUp;

  /// Punts extra per haver completat el repte del dia (0 si no).
  final int challengeBonus;

  int get total => result.total + challengeBonus;
}

class FeedController extends ChangeNotifier {
  FeedController(this._repo, {PointsEngine? engine}) : _engine = engine ?? PointsEngine();

  final FeedRepository _repo;
  final PointsEngine _engine;

  /// La UI hi escolta per mostrar "+20 punts".
  final ValueNotifier<RewardEvent?> rewards = ValueNotifier(null);

  /// Passos del mòbil. Cada 2.000 passos suma punts. L'app crida steps.start().
  late final StepTracker steps = StepTracker(onMilestone: () => registerAction(CivicActionType.walk));

  bool loading = false;
  bool loadingMore = false;
  String? error;
  UserProfile? user;
  List<Post> posts = [];
  String? _cursor;
  bool hasMore = true;
  FeedScope scope = FeedScope.explore;
  DailyChallenge? challenge;
  List<BarriScore> barriRanking = [];
  List<NeighbourScore> neighbourRanking = [];
  List<NeighbourScore> cityRanking = [];

  /// Mode competició: rànquings i "et falten X punts per superar…".
  /// Activat per defecte; es pot desactivar al perfil si genera ansietat.
  bool competitive = true;
  static const _competitiveKey = 'feed_competitive';

  /// Punts que es poden gastar als comerços.
  int balance = 0;

  /// Mode Ajuntament (demo): mostra el panell per respondre incidències.
  /// Al backend serà un rol d'Auth0, no un interruptor.
  bool adminMode = false;
  static const _adminKey = 'feed_admin_mode';

  Future<void> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      competitive = prefs.getBool(_competitiveKey) ?? true;
      adminMode = prefs.getBool(_adminKey) ?? false;
      notifyListeners();
    } catch (_) {
      // Sense preferències (p. ex. als tests): es queda el valor per defecte.
    }
  }

  Future<void> setCompetitive(bool value) async {
    competitive = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_competitiveKey, value);
    } catch (_) {}
  }

  Future<void> setAdminMode(bool value) async {
    adminMode = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_adminKey, value);
    } catch (_) {}
  }

  /// Posició a la ciutat i al barri (null si encara no s'ha carregat).
  int? get cityPosition => _positionIn(cityRanking);
  int? get barriPosition => _positionIn(neighbourRanking);
  int? _positionIn(List<NeighbourScore> list) {
    final i = list.indexWhere((n) => n.user.id == myId);
    return i < 0 ? null : list[i].position;
  }

  String? get myId => user?.summary.id;
  LevelProgress? get level => user == null ? null : Levels.progressFor(user!.points);

  /// La ratxa està en perill si avui encara no s'ha fet cap acció.
  bool get streakAtRisk => (user?.actionsToday ?? 1) == 0 && (user?.streakDays ?? 0) > 0;

  Future<void> load() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repo.currentUser(),
        _repo.fetchFeed(scope: scope),
        _repo.dailyChallenge(),
        _repo.barriRanking(),
        _repo.neighbourRanking(),
        _repo.neighbourRanking(cityWide: true),
      ]);
      user = results[0] as UserProfile;
      final page = results[1] as FeedPage;
      posts = page.posts;
      _cursor = page.nextCursor;
      hasMore = page.hasMore;
      challenge ??= results[2] as DailyChallenge;
      barriRanking = results[3] as List<BarriScore>;
      neighbourRanking = results[4] as List<NeighbourScore>;
      cityRanking = results[5] as List<NeighbourScore>;
      balance = await _repo.balance();
    } catch (e) {
      error = '$e';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (loadingMore || !hasMore || loading) return;
    loadingMore = true;
    notifyListeners();
    try {
      final page = await _repo.fetchFeed(scope: scope, cursor: _cursor);
      final known = posts.map((p) => p.id).toSet();
      posts = [...posts, ...page.posts.where((p) => !known.contains(p.id))];
      _cursor = page.nextCursor;
      hasMore = page.hasMore;
    } finally {
      loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> setScope(FeedScope value) async {
    if (value == scope) return;
    scope = value;
    posts = [];
    hasMore = true;
    notifyListeners();
    await load();
  }

  Future<void> toggleLike(Post post) async {
    final value = !post.likedByMe;
    _replace(post.copyWith(likedByMe: value, likeCount: post.likeCount + (value ? 1 : -1)));
    await _repo.setLike(post.id, value: value);
  }

  Future<void> confirmReport(Post post) async {
    final me = myId;
    if (me == null || post.incident == null) return;
    if (post.confirmedBy(me) || post.author.id == me) return;
    final updated = await _repo.setSupport(post, value: true);
    _replace(post.copyWith(incident: updated));
    await registerAction(CivicActionType.confirmReport);
  }

  Future<List<Comment>> comments(Post post) => _repo.comments(post.id);

  Future<Comment> addComment(Post post, String body) async {
    final c = await _repo.addComment(post.id, body);
    final current = posts.firstWhere((p) => p.id == post.id, orElse: () => post);
    _replace(current.copyWith(commentCount: current.commentCount + 1));
    return c;
  }

  Future<Comment> editComment(Post post, Comment comment, String body) =>
      _repo.editComment(post.id, comment.id, body);

  Future<void> deleteComment(Post post, Comment comment) async {
    await _repo.deleteComment(post.id, comment.id);
    final current = posts.firstWhere((p) => p.id == post.id, orElse: () => post);
    if (current.commentCount > 0) _replace(current.copyWith(commentCount: current.commentCount - 1));
  }

  Future<UserProfile> profileOf(String userId) => _repo.userProfile(userId);
  Future<List<Post>> postsOf(String userId) => _repo.userPosts(userId);

  Future<void> setFollow(String userId, {required bool value}) async {
    await _repo.setFollow(userId, value: value);
    if (scope == FeedScope.following) await load();
  }

  Future<void> shareStats(ActivityStats stats, {String? text}) async {
    final post = await _repo.publishStats(stats, text: text);
    posts = [post, ...posts];
    notifyListeners();
    await registerAction(CivicActionType.shareStats);
  }

  Future<void> shareWrap(MonthlyWrap wrap) async {
    final post = await _repo.publishWrap(wrap);
    posts = [post, ...posts];
    notifyListeners();
  }

  Future<ActivityStats> weeklyStats() => _repo.weeklyStats();
  Future<MonthlyWrap> monthlyWrap() => _repo.monthlyWrap();

  /// Suma punts per una acció. El mapa hi arriba a través de
  /// GamifiedIncidentRepository; reciclar i bus, des del botó "Registra".
  /// Amb [verified] (QR de la parada o del comerç) els punts base es doblen.
  Future<void> registerAction(CivicActionType action, {bool verified = false}) async {
    var current = user;
    if (current == null) {
      user = await _repo.currentUser();
      current = user!;
    }

    final result = _engine.reward(action, streakDays: current.streakDays, verified: verified);
    var challengeBonus = 0;
    final c = challenge;
    if (c != null && !c.completed && c.action == action) {
      challenge = c.withProgress(c.progress + 1);
      if (challenge!.completed) challengeBonus = c.rewardPoints;
    }

    final total = result.total + challengeBonus;
    final before = current.points;
    await _repo.registerAction(action, total);
    user = await _repo.currentUser();
    neighbourRanking = await _repo.neighbourRanking();
    cityRanking = await _repo.neighbourRanking(cityWide: true);
    barriRanking = await _repo.barriRanking();
    balance = await _repo.balance();

    rewards.value = RewardEvent(
      result,
      levelUp: Levels.levelUp(before, before + total),
      challengeBonus: challengeBonus,
    );
    notifyListeners();
  }

  /// Cridat quan el mapa canvia incidències: suma punts i refresca el feed.
  Future<void> onMapAction(CivicActionType action) async {
    await registerAction(action);
    await load();
  }

  // ---------------------------------------------------------------- premis

  Future<List<Reward>> availableRewards() => _repo.rewards();
  Future<List<Voucher>> myVouchers() => _repo.vouchers();

  Future<Voucher> redeem(Reward reward) async {
    final voucher = await _repo.redeem(reward.id);
    balance = await _repo.balance();
    notifyListeners();
    return voucher;
  }

  // ---------------------------------------------------------------- Ajuntament

  /// Totes les incidències, per al panell de l'Ajuntament.
  Future<List<Post>> allReports() async {
    final all = <Post>[];
    String? cursor;
    do {
      final page = await _repo.fetchFeed(scope: FeedScope.explore, cursor: cursor);
      all.addAll(page.posts.where((p) => p.kind == PostKind.report));
      cursor = page.nextCursor;
    } while (cursor != null);
    return all;
  }

  /// Qui reporta on: l'històric del servidor més les incidències d'ara.
  Future<FlowStats> barriFlows() async {
    final flows = [...await _repo.reportFlows()];
    for (final p in await allReports()) {
      final from = p.author.neighborhood;
      final incident = p.incident;
      if (incident == null || !Barris.centres.containsKey(from)) continue;
      final known = Barris.centres.containsKey(incident.neighborhood);
      flows.add(BarriFlow(from: from!, to: known ? incident.neighborhood! : Barris.nearest(incident.position), count: 1));
    }
    return FlowStats(flows);
  }

  /// Barris on l'Ajuntament ha decidit posar més premis o reptes (demo, en memòria).
  final boostedBarris = <String, Set<BarriBoost>>{};

  void boostBarri(String barri, BarriBoost boost) {
    boostedBarris.putIfAbsent(barri, () => {}).add(boost);
    notifyListeners();
  }

  /// Resposta oficial. Si l'Ajuntament la dona per resolta i la incidència
  /// és meva, em toquen els punts de "incidència resolta".
  Future<void> respondAsCityHall(Post post, TicketStage stage, String message, {Uint8List? photo}) async {
    await _repo.addOfficialUpdate(post.id, stage, message, photo: photo);
    if (stage == TicketStage.resolved && post.stage != TicketStage.resolved && post.author.id == myId) {
      await registerAction(CivicActionType.reportResolved);
    }
    await load();
  }

  void _replace(Post updated) {
    posts = [for (final p in posts) p.id == updated.id ? updated : p];
    notifyListeners();
  }

  @override
  void dispose() {
    rewards.dispose();
    steps.dispose();
    super.dispose();
  }
}

enum BarriBoost { rewards, challenge }
