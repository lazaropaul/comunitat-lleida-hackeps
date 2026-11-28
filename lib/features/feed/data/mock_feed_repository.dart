import '../gamification/points_engine.dart';
import '../models/civic_action.dart';
import '../models/monthly_wrap.dart';
import '../models/perspective.dart';
import '../models/post.dart';
import '../models/user_profile.dart';
import 'feed_repository.dart';

/// Dades d'exemple de Lleida per a la demo mentre no hi ha backend.
class MockFeedRepository implements FeedRepository {
  MockFeedRepository() {
    _posts.addAll(_seedPosts());
  }

  static const _me = UserSummary(id: 'me', name: 'Mireia Terricabras', barri: 'Cappont');

  UserProfile _user = const UserProfile(
    summary: _me,
    points: 80 + PointsEngine.welcomePoints,
    streakDays: 4,
    streakFreezes: 1,
    actionsToday: 0,
  );

  final List<Post> _posts = [];
  int _idCounter = 100;

  Future<void> _latency() => Future.delayed(const Duration(milliseconds: 250));

  @override
  Future<UserProfile> currentUser() async {
    await _latency();
    return _user;
  }

  @override
  Future<List<Post>> fetchFeed({FeedFilter filter = FeedFilter.all}) async {
    await _latency();
    final list = switch (filter) {
      FeedFilter.all => _posts,
      FeedFilter.reports => _posts.where((p) => p.kind == PostKind.report),
      FeedFilter.achievements => _posts.where((p) => p.kind != PostKind.report),
    };
    final sorted = list.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted.take(20).toList();
  }

  @override
  Future<void> setKudos(String postId, {required bool value}) async {
    _update(postId, (p) {
      if (p.kudosByMe == value) return p;
      return p.copyWith(kudosByMe: value, kudos: p.kudos + (value ? 1 : -1));
    });
  }

  @override
  Future<void> confirmReport(String postId) async {
    _update(postId, (p) {
      if (p.confirmedByMe) return p;
      return p.copyWith(confirmedByMe: true, confirmations: p.confirmations + 1);
    });
  }

  @override
  Future<void> registerAction(CivicActionType action, int points) async {
    _user = _user.copyWith(
      points: _user.points + points,
      actionsToday: _user.actionsToday + 1,
    );
  }

  @override
  Future<Post> publishStats(ActivityStats stats, {String? text}) async {
    await _latency();
    final post = Post(
      id: 'p${_idCounter++}',
      author: _me,
      kind: PostKind.statsShare,
      createdAt: DateTime.now(),
      text: text,
      stats: stats,
    );
    _posts.add(post);
    return post;
  }

  @override
  Future<Post> publishWrap(MonthlyWrap wrap) async {
    await _latency();
    final post = Post(
      id: 'p${_idCounter++}',
      author: _me,
      kind: PostKind.wrapShare,
      createdAt: DateTime.now(),
      wrap: wrap,
    );
    _posts.add(post);
    return post;
  }

  @override
  Future<ActivityStats> weeklyStats() async {
    await _latency();
    return const ActivityStats(
      periodLabel: 'Aquesta setmana',
      busTrips: 9,
      recycledKg: 6.5,
      reports: 2,
      resolvedReports: 1,
    );
  }

  @override
  Future<MonthlyWrap> monthlyWrap() async {
    await _latency();
    return MonthlyWrap(
      monthLabel: 'Novembre 2026',
      stats: const ActivityStats(
        periodLabel: 'Novembre',
        busTrips: 34,
        recycledKg: 27.4,
        reports: 7,
        resolvedReports: 5,
      ),
      points: _user.points,
      kudosReceived: 48,
      longestStreak: 12,
      topCategory: ReportCategory.container,
      favouriteStop: 'Av. Prat de la Riba',
      barri: _me.barri,
      barriTopPercent: 8,
      archetype: 'Guardiana de Cappont',
      archetypeDescription:
          'Detectes els problemes abans que ningú i no pares fins que es resolen. '
          'Aquest mes, 5 de les teves 7 incidències ja estan arreglades.',
    );
  }

  @override
  Future<List<BarriScore>> barriRanking() async {
    await _latency();
    return const [
      BarriScore(barri: 'Cappont', points: 12840, activeNeighbours: 213),
      BarriScore(barri: 'Pardinyes', points: 11950, activeNeighbours: 198),
      BarriScore(barri: 'Centre Històric', points: 10420, activeNeighbours: 176),
      BarriScore(barri: 'Universitat', points: 9870, activeNeighbours: 160),
      BarriScore(barri: 'Balàfia', points: 8310, activeNeighbours: 131),
    ];
  }

  @override
  Future<DailyChallenge> dailyChallenge() async {
    await _latency();
    return const DailyChallenge(
      title: 'Confirma 2 incidències del teu barri',
      action: CivicActionType.confirmReport,
      goal: 2,
      progress: 0,
      rewardPoints: 15,
    );
  }

  void _update(String id, Post Function(Post) change) {
    final i = _posts.indexWhere((p) => p.id == id);
    if (i != -1) _posts[i] = change(_posts[i]);
  }

  static List<Post> _seedPosts() {
    final now = DateTime.now();
    const laia = UserSummary(id: 'u1', name: 'Laia Puig', barri: 'Cappont');
    const jordi = UserSummary(id: 'u2', name: 'Jordi Solé', barri: 'Centre Històric');
    const aina = UserSummary(id: 'u3', name: 'Aina Roca', barri: 'Pardinyes');
    const marc = UserSummary(id: 'u4', name: 'Marc Vidal', barri: 'Cappont');
    const nuria = UserSummary(id: 'u5', name: 'Núria Farré', barri: 'Universitat');

    return [
      Post(
        id: 'p1',
        author: laia,
        kind: PostKind.report,
        createdAt: now.subtract(const Duration(minutes: 25)),
        text: 'Contenidor de rebuig desbordat des de diumenge. Hi ha bosses a terra.',
        category: ReportCategory.container,
        status: ReportStatus.open,
        location: const PostLocation(lat: 41.6106, lng: 0.6331, placeName: 'Av. de Prat de la Riba'),
        confirmations: 6,
        kudos: 11,
        comments: 3,
        perspectives: const [
          PerspectiveImpact(profile: CitizenProfile.neighbour, score: -2, comment: 'Males olors i brutícia davant de casa.'),
          PerspectiveImpact(profile: CitizenProfile.elderly, score: -2, comment: 'Les bosses ocupen la vorera i obliguen a baixar a la calçada.'),
          PerspectiveImpact(profile: CitizenProfile.shopkeeper, score: -1, comment: 'Fa mala imatge als clients que passen.'),
          PerspectiveImpact(profile: CitizenProfile.youth, score: 0, comment: 'Molesta, però no canvia gaire el seu dia a dia.'),
          PerspectiveImpact(profile: CitizenProfile.nightWoman, score: -1, comment: 'De nit, un racó brut i fosc es percep més insegur.'),
        ],
      ),
      Post(
        id: 'p2',
        author: jordi,
        kind: PostKind.report,
        createdAt: now.subtract(const Duration(hours: 2)),
        text: 'Cada divendres i dissabte hi ha música alta fins a les 3 a la plaça.',
        category: ReportCategory.noise,
        status: ReportStatus.inProgress,
        location: const PostLocation(lat: 41.6152, lng: 0.6265, placeName: 'Plaça del Dipòsit'),
        confirmations: 14,
        kudos: 9,
        comments: 12,
        perspectives: const [
          PerspectiveImpact(profile: CitizenProfile.neighbour, score: -2, comment: 'No poden descansar el cap de setmana.'),
          PerspectiveImpact(profile: CitizenProfile.youth, score: 1, comment: 'És un dels pocs llocs del centre on poden trobar-se sense gastar.'),
          PerspectiveImpact(profile: CitizenProfile.shopkeeper, score: 1, comment: 'Els bars de la zona fan més caixa aquestes nits.'),
          PerspectiveImpact(profile: CitizenProfile.nightWoman, score: 1, comment: 'Una plaça amb gent es percep més segura que una de buida.'),
          PerspectiveImpact(profile: CitizenProfile.elderly, score: -1, comment: 'El soroll i la brutícia de l\'endemà els afecta més.'),
        ],
      ),
      Post(
        id: 'p3',
        author: aina,
        kind: PostKind.statsShare,
        createdAt: now.subtract(const Duration(hours: 4)),
        text: 'Setmana sense cotxe! El L5 ja és casa meva 🚌',
        stats: const ActivityStats(periodLabel: 'Aquesta setmana', busTrips: 12, recycledKg: 4.2, reports: 1, resolvedReports: 1),
        kudos: 23,
        comments: 4,
      ),
      Post(
        id: 'p4',
        author: nuria,
        kind: PostKind.report,
        createdAt: now.subtract(const Duration(hours: 7)),
        text: 'Tres fanals apagats al camí del parc. De nit no s\'hi veu res.',
        category: ReportCategory.lighting,
        status: ReportStatus.open,
        location: const PostLocation(lat: 41.6235, lng: 0.6189, placeName: 'Parc de l\'Escorxador'),
        confirmations: 3,
        kudos: 15,
        comments: 2,
        perspectives: const [
          PerspectiveImpact(profile: CitizenProfile.nightWoman, score: -2, comment: 'Evita passar-hi i fa una volta més llarga per tornar a casa.'),
          PerspectiveImpact(profile: CitizenProfile.elderly, score: -2, comment: 'Risc de caiguda per no veure els desnivells.'),
          PerspectiveImpact(profile: CitizenProfile.neighbour, score: -1, comment: 'Sensació d\'abandonament del barri.'),
          PerspectiveImpact(profile: CitizenProfile.youth, score: 0, comment: 'Hi continuen passant, però amb menys seguretat.'),
          PerspectiveImpact(profile: CitizenProfile.shopkeeper, score: 0, comment: 'No hi ha comerços en aquest tram.'),
        ],
      ),
      Post(
        id: 'p5',
        author: marc,
        kind: PostKind.achievement,
        createdAt: now.subtract(const Duration(hours: 20)),
        text: 'La seva incidència a la parada de Rambla Ferran s\'ha resolt. Gràcies a 9 veïns que la van confirmar!',
        category: ReportCategory.busStop,
        status: ReportStatus.resolved,
        kudos: 31,
        comments: 5,
      ),
    ];
  }
}
