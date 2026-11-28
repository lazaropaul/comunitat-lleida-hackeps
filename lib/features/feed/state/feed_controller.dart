import 'package:flutter/foundation.dart';

import '../data/feed_repository.dart';
import '../gamification/points_engine.dart';
import '../models/civic_action.dart';
import '../models/monthly_wrap.dart';
import '../models/post.dart';
import '../models/user_profile.dart';

/// Esdeveniment de recompensa que la UI mostra com a toast.
class RewardEvent {
  const RewardEvent(this.result, {this.levelUp, this.challengeCompleted = false});

  final RewardResult result;
  final Level? levelUp;
  final bool challengeCompleted;
}

class FeedController extends ChangeNotifier {
  FeedController(this._repo, {PointsEngine? engine}) : _engine = engine ?? PointsEngine();

  final FeedRepository _repo;
  final PointsEngine _engine;

  /// La UI hi escolta per mostrar "+20 punts" al moment.
  final ValueNotifier<RewardEvent?> rewards = ValueNotifier(null);

  bool loading = true;
  String? error;
  UserProfile? user;
  List<Post> posts = [];
  FeedFilter filter = FeedFilter.all;
  DailyChallenge? challenge;
  List<BarriScore> ranking = [];

  LevelProgress? get level => user == null ? null : Levels.progressFor(user!.points);

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repo.currentUser(),
        _repo.fetchFeed(filter: filter),
        _repo.dailyChallenge(),
        _repo.barriRanking(),
      ]);
      user = results[0] as UserProfile;
      posts = results[1] as List<Post>;
      challenge ??= results[2] as DailyChallenge;
      ranking = results[3] as List<BarriScore>;
    } catch (e) {
      error = 'No s\'ha pogut carregar el feed';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> setFilter(FeedFilter value) async {
    if (value == filter) return;
    filter = value;
    posts = await _repo.fetchFeed(filter: filter);
    notifyListeners();
  }

  Future<void> toggleKudos(Post post) async {
    final value = !post.kudosByMe;
    _replace(post.copyWith(kudosByMe: value, kudos: post.kudos + (value ? 1 : -1)));
    await _repo.setKudos(post.id, value: value);
  }

  Future<void> confirmReport(Post post) async {
    if (post.confirmedByMe || post.author.id == user?.summary.id) return;
    _replace(post.copyWith(confirmedByMe: true, confirmations: post.confirmations + 1));
    await _repo.confirmReport(post.id);
    await registerAction(CivicActionType.confirmReport);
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

  /// Punt d'entrada per a la resta de l'app: el mapa la crida quan
  /// l'usuari reporta, recicla o valida un viatge en bus.
  Future<void> registerAction(CivicActionType action) async {
    final current = user;
    if (current == null) return;

    final result = _engine.reward(
      action,
      streakDays: current.streakDays,
      actionsToday: current.actionsToday,
    );

    var total = result.total;
    var challengeDone = false;
    final c = challenge;
    if (c != null && !c.completed && c.action == action) {
      challenge = c.withProgress(c.progress + 1);
      if (challenge!.completed) {
        challengeDone = true;
        total += c.rewardPoints;
      }
    }

    final before = current.points;
    user = current.copyWith(
      points: before + total,
      actionsToday: current.actionsToday + 1,
    );
    await _repo.registerAction(action, total);

    rewards.value = RewardEvent(
      result,
      levelUp: Levels.levelUp(before, before + total),
      challengeCompleted: challengeDone,
    );
    notifyListeners();
  }

  /// El mapa hi pot afegir una incidència nova perquè surti al feed
  /// sense esperar a recarregar.
  void addPost(Post post) {
    posts = [post, ...posts];
    notifyListeners();
  }

  void _replace(Post updated) {
    posts = [for (final p in posts) p.id == updated.id ? updated : p];
    notifyListeners();
  }

  @override
  void dispose() {
    rewards.dispose();
    super.dispose();
  }
}
