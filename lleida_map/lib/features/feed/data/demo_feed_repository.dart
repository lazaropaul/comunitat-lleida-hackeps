import 'dart:typed_data';

import 'package:latlong2/latlong.dart';

import '../../../data/api/api_client.dart';
import '../../../data/incident_repository.dart';
import '../../../models/incident.dart';
import '../gamification/points_engine.dart';
import '../models/action_outcome.dart';
import '../models/barri_flow.dart';
import '../models/civic_action.dart';
import '../models/monthly_wrap.dart';
import '../models/official_update.dart';
import '../models/perspective.dart';
import '../models/post.dart';
import '../models/qr_place.dart';
import '../models/reward.dart';
import '../models/user_profile.dart';
import 'feed_repository.dart';
import 'mock_perspectives.dart';

/// Feed de demo: barreja les incidències reals del mapa (IncidentRepository)
/// amb veïns i publicacions d'exemple perquè el feed es vegi viu.
/// Quan hi hagi backend, se substitueix per una implementació HTTP.
class DemoFeedRepository implements FeedRepository, GamificationRepository {
  /// [engine] calcula els punts al mòbil (els tests n'hi posen un sense sorpreses).
  DemoFeedRepository({
    required IncidentRepository incidents,
    required Future<String> userId,
    PointsEngine? engine,
  })  : _incidents = incidents,
        _userIdFuture = userId,
        _engine = engine ?? PointsEngine();

  final IncidentRepository _incidents;
  final Future<String> _userIdFuture;
  final PointsEngine _engine;

  static const _pageSize = 8;
  static const _maxGenerated = 120;

  late UserSummary _me;
  late UserProfile _profile;
  Future<void>? _initFuture;

  final List<Post> _seedPosts = [];
  final List<Post> _ownPosts = [];
  final Map<String, Incident> _seedIncidents = {};
  final Map<String, int> _likes = {};
  final Set<String> _likedByMe = {};
  final Map<String, List<Comment>> _comments = {};

  /// Respostes de l'Ajuntament per incidència (les escriurà el panell d'administració).
  final Map<String, List<OfficialUpdate>> _updates = {};
  final Set<String> _following = {'u1', 'u4'};
  final Map<CivicActionType, int> _sessionActions = {};
  int _idCounter = 0;
  int _spent = 0;
  final List<Voucher> _vouchers = [];

  static const _rewards = [
    Reward(id: 'r1', shop: 'Fleca Cappont', title: 'Un cafè i un croissant', cost: 60, neighborhood: 'Cappont'),
    Reward(
        id: 'r2',
        shop: 'Llibreria La Fatxenda',
        title: '10% de descompte en llibres',
        cost: 120,
        neighborhood: 'Centre Històric',
        kind: RewardKind.culture),
    Reward(
        id: 'r3',
        shop: 'Teatre de la Llotja',
        title: '2x1 en una entrada',
        cost: 250,
        neighborhood: 'Rambla Ferran',
        kind: RewardKind.culture),
    Reward(
        id: 'r4',
        shop: 'Piscines Municipals',
        title: 'Una entrada gratis',
        cost: 180,
        neighborhood: 'Pardinyes',
        kind: RewardKind.sport),
    Reward(
        id: 'r5',
        shop: 'Mercat del Pla',
        title: "5 € en fruita de l'Horta",
        cost: 200,
        neighborhood: 'Pardinyes',
        kind: RewardKind.shop),
    Reward(
        id: 'r6',
        shop: 'Autobusos de Lleida',
        title: 'Targeta de 10 viatges',
        cost: 400,
        neighborhood: 'Lleida',
        kind: RewardKind.transport),
  ];

  /// Una sola inicialització encara que es cridin diversos mètodes alhora.
  Future<void> _init() => _initFuture ??= _doInit();

  Future<void> _doInit() async {
    final id = await _userIdFuture;
    _me = UserSummary(id: id, username: 'mireia', displayName: 'Mireia', neighborhood: 'Cappont');
    _profile = UserProfile(
      summary: _me,
      points: 80 + PointsEngine.welcomePoints,
      streakDays: 4,
      streakFreezes: 1,
      actionsToday: 0,
      followers: 37,
      following: _following.length,
    );
    _buildSeed();
  }

  Future<void> _latency() => Future.delayed(const Duration(milliseconds: 200));

  // ---------------------------------------------------------------- usuaris

  static const _neighbours = [
    UserSummary(id: 'u1', username: 'laiapuig', displayName: 'Laia Puig', neighborhood: 'Cappont'),
    UserSummary(id: 'u2', username: 'jordisole', displayName: 'Jordi Solé', neighborhood: 'Centre Històric'),
    UserSummary(id: 'u3', username: 'ainaroca', displayName: 'Aina Roca', neighborhood: 'Pardinyes'),
    UserSummary(id: 'u4', username: 'marcvidal', displayName: 'Marc Vidal', neighborhood: 'Cappont'),
    UserSummary(id: 'u5', username: 'nuriafarre', displayName: 'Núria Farré', neighborhood: 'Universitat'),
    UserSummary(id: 'u6', username: 'pauribes', displayName: 'Pau Ribes', neighborhood: 'Cappont'),
    UserSummary(id: 'u7', username: 'carlamas', displayName: 'Carla Mas', neighborhood: 'Balàfia'),
  ];

  static const _neighbourPoints = {
    'u1': 342,
    'u2': 520,
    'u3': 610,
    'u4': 128,
    'u5': 275,
    'u6': 96,
    'u7': 410,
  };

  /// Les veïnes d'exemple del mapa (DemoIncidents) es mostren com a veïns del feed.
  static const _mapDemoAuthors = {'demo-veina-1': 'u1', 'demo-veina-2': 'u3', 'demo-veina-3': 'u5'};

  UserSummary _user(String id) {
    if (id == _me.id || id.isEmpty) return _me;
    final alias = _mapDemoAuthors[id] ?? id;
    return _neighbours.firstWhere(
      (u) => u.id == alias,
      orElse: () =>
          UserSummary(id: id, username: 'vei', displayName: 'Veí de Lleida', neighborhood: 'Lleida'),
    );
  }

  /// Les incidències del backend porten el nom de qui les va reportar.
  UserSummary _authorOf(Incident i) => i.authorName == null || i.authorId == _me.id
      ? _user(i.authorId)
      : UserSummary(
          id: i.authorId,
          username: i.authorUsername ?? 'vei',
          displayName: i.authorName,
          neighborhood: i.neighborhood,
        );

  // ---------------------------------------------------------------- feed

  @override
  Future<UserProfile> currentUser() async {
    await _init();
    final mine = (await _incidents.fetchAll()).where((i) => i.authorId == _me.id).length;
    _profile = _profile.copyWith(reportsCount: mine);
    return _profile.copyWith(weekStats: await weeklyStats());
  }

  @override
  Future<FeedPage> fetchFeed({required FeedScope scope, String? cursor}) async {
    await _init();
    await _latency();

    final real = [for (final i in await _incidents.fetchAll()) _postFromIncident(i)];
    final all = [...real, ..._ownPosts, ..._seedPosts, ..._generated()]
        .where((p) => switch (scope) {
              FeedScope.explore => true,
              FeedScope.following => _following.contains(p.author.id),
              FeedScope.neighborhood => p.author.id == _me.id || p.author.neighborhood == _me.neighborhood,
            })
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    // Les incidències amb resposta recent de l'Ajuntament surten fixades a dalt.
    final withUpdates = [for (final p in all) _withUpdates(p)];
    all
      ..clear()
      ..addAll([...withUpdates.where((p) => p.pinned), ...withUpdates.where((p) => !p.pinned)]);

    final start = int.tryParse(cursor ?? '0') ?? 0;
    final end = (start + _pageSize).clamp(0, all.length).toInt();
    final page = all.sublist(start.clamp(0, all.length).toInt(), end);
    return FeedPage(
      posts: [for (final p in page) _withSocial(p)],
      nextCursor: end < all.length ? '$end' : null,
    );
  }

  Post _postFromIncident(Incident i) => Post(
        id: i.id,
        author: _authorOf(i),
        kind: PostKind.report,
        createdAt: i.createdAt,
        text: i.description.isEmpty ? null : i.description,
        incident: i,
        perspectives: mockPerspectives(i.type),
      );

  /// Resposta automàtica de "rebuda" per a qualsevol incidència nova: qui
  /// reporta veu de seguida que algú l'ha llegit.
  Post _withUpdates(Post p) {
    final incident = p.incident;
    if (p.kind != PostKind.report || incident == null) return p;
    final list = _updates[p.id] ??
        [
          OfficialUpdate(
            stage: switch (incident.status) {
              IncidentStatus.oberta => TicketStage.received,
              IncidentStatus.enCurs => TicketStage.inProgress,
              IncidentStatus.resolta => TicketStage.resolved,
            },
            message: switch (incident.status) {
              IncidentStatus.resolta => 'Incidència resolta. Gràcies per avisar!',
              IncidentStatus.enCurs => "L'equip municipal hi està treballant.",
              IncidentStatus.oberta =>
                "Hem rebut la incidència. L'equip municipal la revisarà en menys de 48 hores.",
            },
            at: incident.createdAt.add(const Duration(minutes: 2)),
            automatic: true,
          ),
        ];
    return p.copyWith(updates: list);
  }

  Post _withSocial(Post p) => p.copyWith(
        likeCount: _likes[p.id] ?? p.likeCount,
        likedByMe: _likedByMe.contains(p.id),
        commentCount: _comments[p.id]?.length ?? p.commentCount,
        incident: _seedIncidents[p.id],
      );

  @override
  Future<void> setLike(String postId, {required bool value}) async {
    final current = _likes[postId] ?? _findPost(postId)?.likeCount ?? 0;
    if (value && _likedByMe.add(postId)) _likes[postId] = current + 1;
    if (!value && _likedByMe.remove(postId)) _likes[postId] = current - 1;
  }

  @override
  Future<Incident> setSupport(Post post, {required bool value}) async {
    final incident = post.incident!;
    final seed = _seedIncidents[post.id];
    if (seed == null) {
      return _incidents.setVote(incident.id, _me.id, value ? Vote.suport : null);
    }
    final supporters = {...seed.supporters};
    final rejecters = {...seed.rejecters}..remove(_me.id);
    value ? supporters.add(_me.id) : supporters.remove(_me.id);
    final updated = seed.copyWith(supporters: supporters.toList(), rejecters: rejecters.toList());
    _seedIncidents[post.id] = updated;
    return updated;
  }

  Post? _findPost(String id) {
    for (final p in [..._ownPosts, ..._seedPosts]) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Sense backend no hi ha IA: els textos fixos per tipus d'incidència.
  @override
  Future<Perspectives> perspectives(String postId) async {
    await _latency();
    final post = _findPost(postId) ?? await _findAnyPost(postId);
    return Perspectives(items: post.perspectives);
  }

  // ---------------------------------------------------------------- comentaris

  @override
  Future<List<Comment>> comments(String postId) async {
    await _latency();
    return List.unmodifiable(_ensureComments(postId));
  }

  final Map<String, List<Comment>> _officialComments = {};

  /// La primera vegada crea els comentaris d'exemple perquè la xifra del post quadri,
  /// amb els de l'Ajuntament inclosos.
  List<Comment> _ensureComments(String postId) => _comments.putIfAbsent(postId, () {
        final official = _officialComments[postId] ?? const <Comment>[];
        final base = _findPost(postId)?.commentCount ?? 0;
        final fake = (base - official.length).clamp(0, 50).toInt();
        return [...official, ..._fakeComments(postId, fake)];
      });

  @override
  Future<Comment> addComment(String postId, String body) async {
    final c = Comment(id: 'c${_idCounter++}', author: _me, body: body, createdAt: DateTime.now());
    _comments[postId] = [..._ensureComments(postId), c];
    return c;
  }

  @override
  Future<Comment> editComment(String postId, String commentId, String body) async {
    final list = _comments[postId] ?? const <Comment>[];
    final i = list.indexWhere((c) => c.id == commentId && c.author.id == _me.id);
    if (i < 0) throw StateError('Comentari no trobat');
    final updated = list[i].edit(body);
    _comments[postId] = [...list]..[i] = updated;
    return updated;
  }

  @override
  Future<void> deleteComment(String postId, String commentId) async {
    final list = _comments[postId] ?? const <Comment>[];
    _comments[postId] = list.where((c) => !(c.id == commentId && c.author.id == _me.id)).toList();
  }

  List<Comment> _fakeComments(String postId, int count) {
    const bodies = [
      'Jo també hi passo cada dia, a veure si ho arreglen aviat.',
      'Confirmat, avui encara estava igual.',
      'Gràcies per avisar!',
      'Ho he comentat a la comunitat de veïns.',
      'Això passa sovint en aquesta zona.',
    ];
    return [
      for (var i = 0; i < count; i++)
        Comment(
          id: '$postId-c$i',
          author: _neighbours[(i + postId.hashCode) % _neighbours.length],
          body: bodies[i % bodies.length],
          createdAt: DateTime.now().subtract(Duration(minutes: 20 * (count - i))),
        ),
    ];
  }

  // ---------------------------------------------------------------- perfils

  @override
  Future<UserProfile> userProfile(String userId) async {
    await _init();
    if (userId == _me.id) return currentUser();
    final u = _user(userId);
    final points = _neighbourPoints[userId] ?? 50;
    return UserProfile(
      summary: u,
      points: points,
      streakDays: points ~/ 40,
      streakFreezes: 0,
      actionsToday: 0,
      followers: points ~/ 6,
      following: points ~/ 9,
      reportsCount: points ~/ 30,
      isFollowedByMe: _following.contains(userId),
      weekStats: ActivityStats(
        busTrips: points ~/ 45,
        recycledKg: points / 60,
        reports: points ~/ 120,
        resolvedReports: points ~/ 200,
      ),
    );
  }

  @override
  Future<List<Post>> userPosts(String userId) async {
    await _init();
    final page = await fetchFeed(scope: FeedScope.explore);
    final all = [...page.posts];
    var cursor = page.nextCursor;
    while (cursor != null && all.length < 60) {
      final next = await fetchFeed(scope: FeedScope.explore, cursor: cursor);
      all.addAll(next.posts);
      cursor = next.nextCursor;
    }
    return all.where((p) => p.author.id == userId).toList();
  }

  @override
  Future<void> setFollow(String userId, {required bool value}) async {
    value ? _following.add(userId) : _following.remove(userId);
  }

  /// Els veïns d'exemple, dels que tenen més punts als que menys.
  @override
  Future<List<UserSummary>> activeNeighbours() async {
    await _init();
    return [..._neighbours]
      ..sort((a, b) => (_neighbourPoints[b.id] ?? 0).compareTo(_neighbourPoints[a.id] ?? 0));
  }

  // ---------------------------------------------------------------- gamificació

  int _sessionCount(CivicActionType a) => _sessionActions[a] ?? 0;

  /// El repte del dia, amb el progrés d'aquesta sessió.
  DailyChallenge _challenge = const DailyChallenge(
    action: CivicActionType.confirmReport,
    goal: 2,
    progress: 0,
    rewardPoints: 25,
  );

  /// Sense backend, els punts es calculen aquí amb les mateixes regles que el
  /// servidor (PointsEngine) i es perden en tancar l'app.
  @override
  Future<ActionOutcome?> registerAction(CivicActionType action, {String? qrCode}) async {
    await _init();
    QrPlace? place;
    if (qrCode != null) {
      place = QrPlace.parse(qrCode, allowLegacy: true);
      if (place == null || place.action != action) throw const ApiException(422, 'invalid_qr');
    }
    final result = _engine.reward(action, streakDays: _profile.streakDays, verified: place != null);

    var challengeBonus = 0;
    final c = _challenge;
    if (!c.completed && c.action == action) {
      _challenge = c.withProgress(c.progress + 1);
      if (_challenge.completed) challengeBonus = c.rewardPoints;
    }

    final total = result.total + challengeBonus;
    _sessionActions[action] = _sessionCount(action) + 1;
    _profile = _profile.copyWith(
      points: _profile.points + total,
      actionsToday: _profile.actionsToday + 1,
      streakDays: _profile.actionsToday == 0 ? _profile.streakDays + 1 : _profile.streakDays,
    );
    return ActionOutcome(
      reward: result,
      challengeBonus: challengeBonus,
      total: total,
      verified: place != null,
      place: place,
      occurredAt: DateTime.now(),
      points: _profile.points,
      balance: _profile.points - _spent,
      level: Levels.progressFor(_profile.points).current.index,
      streakDays: _profile.streakDays,
    );
  }

  @override
  Future<PointsStatus> pointsStatus() async {
    await _init();
    final level = Levels.progressFor(_profile.points);
    return PointsStatus(
      points: _profile.points,
      balance: _profile.points - _spent,
      level: level.current.index,
      nextLevelPoints: level.next?.minPoints,
      streakDays: _profile.streakDays,
      streakFreezes: _profile.streakFreezes,
      actionsToday: _profile.actionsToday,
    );
  }

  // ---------------------------------------------------------------- premis

  @override
  Future<int> balance() async {
    await _init();
    return _profile.points - _spent;
  }

  @override
  Future<List<Reward>> rewards() async => _rewards;

  @override
  Future<List<Voucher>> vouchers() async => List.of(_vouchers.reversed);

  @override
  Future<Voucher> redeem(String rewardId) async {
    final reward = _rewards.firstWhere((r) => r.id == rewardId);
    if (await balance() < reward.cost) throw const ApiException(409, 'not_enough_points');
    _spent += reward.cost;
    final n = (DateTime.now().millisecondsSinceEpoch % 1000000).toString().padLeft(6, '0');
    final voucher = Voucher(code: 'LL-${n.substring(0, 3)}-${n.substring(3)}', reward: reward, createdAt: DateTime.now());
    _vouchers.add(voucher);
    return voucher;
  }

  // ---------------------------------------------------------------- Ajuntament

  @override
  Future<void> addOfficialUpdate(String postId, TicketStage stage, String message, {Uint8List? photo}) async {
    if (stage == TicketStage.resolved && photo == null) {
      throw ArgumentError('Per donar una incidència per resolta cal una foto de prova');
    }
    await _init();
    // Es parteix de l'acús automàtic perquè el seguiment continuï complet.
    final current = _updates[postId] ?? _withUpdates(await _findAnyPost(postId)).updates;
    _updates[postId] = [...current, OfficialUpdate(stage: stage, message: message, at: DateTime.now(), photo: photo)];
  }

  /// Últims 30 dies inventats però amb sentit: cadascú reporta sobretot al
  /// seu barri, molta gent passa pel Centre i la Bordeta i el Secà en tenen pocs.
  @override
  Future<List<BarriFlow>> reportFlows() async {
    await _latency();
    const matrix = {
      'Centre Històric': {'Centre Històric': 64, 'Cappont': 6, 'Universitat': 9, 'Pardinyes': 4},
      'Cappont': {'Cappont': 71, 'Centre Històric': 22, 'Universitat': 5, 'Bordeta': 3},
      'Pardinyes': {'Pardinyes': 58, 'Centre Històric': 18, 'Balàfia': 9, 'Secà de Sant Pere': 4},
      'Universitat': {'Universitat': 39, 'Centre Històric': 27, 'Cappont': 8},
      'Balàfia': {'Balàfia': 33, 'Pardinyes': 14, 'Centre Històric': 11},
      'Secà de Sant Pere': {'Secà de Sant Pere': 9, 'Pardinyes': 12, 'Centre Històric': 7},
      'Bordeta': {'Bordeta': 7, 'Cappont': 10, 'Centre Històric': 6},
    };
    return [
      for (final MapEntry(key: from, value: row) in matrix.entries)
        for (final MapEntry(key: to, value: count) in row.entries) BarriFlow(from: from, to: to, count: count),
    ];
  }

  Future<Post> _findAnyPost(String id) async {
    final real = [for (final i in await _incidents.fetchAll()) _postFromIncident(i)];
    return [...real, ..._seedPosts, ..._ownPosts].firstWhere((p) => p.id == id);
  }

  @override
  Future<Post> publishStats(ActivityStats stats, {String? text}) async {
    await _init();
    final post = Post(
      id: 'own${_idCounter++}',
      author: _me,
      kind: PostKind.statsShare,
      createdAt: DateTime.now(),
      text: text,
      stats: stats,
    );
    _ownPosts.add(post);
    return post;
  }

  @override
  Future<Post> publishWrap(MonthlyWrap wrap) async {
    await _init();
    final post = Post(
      id: 'own${_idCounter++}',
      author: _me,
      kind: PostKind.wrapShare,
      createdAt: DateTime.now(),
      wrap: wrap,
    );
    _ownPosts.add(post);
    return post;
  }

  @override
  Future<ActivityStats> weeklyStats() async {
    await _init();
    final myReports = (await _incidents.fetchAll()).where((i) => i.authorId == _me.id).length;
    return ActivityStats(
      busTrips: 7 + _sessionCount(CivicActionType.publicTransport),
      recycledKg: 5.5 + _sessionCount(CivicActionType.recycle) * 1.2,
      reports: 1 + myReports,
      resolvedReports: 1,
    );
  }

  @override
  Future<MonthlyWrap> monthlyWrap() async {
    await _init();
    await _latency();
    final now = DateTime.now();
    final week = await weeklyStats();
    return MonthlyWrap(
      month: DateTime(now.year, now.month),
      stats: ActivityStats(
        busTrips: 27 + week.busTrips,
        recycledKg: 21.9 + week.recycledKg,
        reports: 5 + week.reports,
        resolvedReports: 5,
      ),
      points: _profile.points,
      kudosReceived: 48,
      longestStreak: 12,
      topCategory: IncidentType.contenidorPle,
      favouriteStop: 'Av. Prat de la Riba',
      neighborhood: _me.neighborhood ?? 'Lleida',
      topPercent: 8,
      archetype: 'Guardiana de Cappont',
      archetypeDescription: 'Detectes els problemes abans que ningú i no pares fins que es resolen. '
          'Aquest mes, 5 de les teves incidències ja estan arreglades.',
    );
  }

  @override
  Future<List<BarriScore>> barriRanking() async {
    await _latency();
    final extra = _profile.points - 105;
    return [
      BarriScore(neighborhood: 'Cappont', points: 12840 + extra, activeNeighbours: 213),
      const BarriScore(neighborhood: 'Pardinyes', points: 12790, activeNeighbours: 198),
      const BarriScore(neighborhood: 'Centre Històric', points: 10420, activeNeighbours: 176),
      const BarriScore(neighborhood: 'Universitat', points: 9870, activeNeighbours: 160),
      const BarriScore(neighborhood: 'Balàfia', points: 8310, activeNeighbours: 131),
    ]..sort((a, b) => b.points.compareTo(a.points));
  }

  @override
  Future<List<NeighbourScore>> neighbourRanking({bool cityWide = false}) async {
    await _init();
    final entries = [
      (_me, _profile.points),
      for (final u in _neighbours.where((u) => cityWide || u.neighborhood == _me.neighborhood))
        (u, _neighbourPoints[u.id] ?? 0),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [
      for (var i = 0; i < entries.length; i++)
        NeighbourScore(user: entries[i].$1, points: entries[i].$2, position: i + 1),
    ];
  }

  @override
  Future<DailyChallenge> dailyChallenge() async {
    await _latency();
    return _challenge;
  }

  // ---------------------------------------------------------------- dades d'exemple

  static const _lleida = LatLng(41.6176, 0.6200);

  Incident _seedIncident(
      String id, IncidentType type, LatLng pos, Duration ago, String author, String text, int supporters,
      {IncidentStatus status = IncidentStatus.oberta}) {
    final incident = Incident(
      id: id,
      type: type,
      position: pos,
      createdAt: DateTime.now().subtract(ago),
      description: text,
      status: status,
      authorId: author,
      supporters: [for (var i = 0; i < supporters; i++) 'seed-supporter-$i'],
    );
    _seedIncidents[id] = incident;
    return incident;
  }

  void _addSeedReport(Incident i, {required int likes, required int comments}) {
    _seedPosts.add(_postFromIncident(i).copyWith(likeCount: likes, commentCount: comments));
  }

  void _seedTickets(DateTime now) {
    _updates['seed-1'] = [
      OfficialUpdate(
        stage: TicketStage.received,
        message: "Hem rebut la incidència. L'equip municipal la revisarà en menys de 48 hores.",
        at: now.subtract(const Duration(minutes: 23)),
      ),
      OfficialUpdate(
        stage: TicketStage.inProgress,
        message: "L'equip de neteja hi passarà demà a primera hora per buidar-lo i recollir les bosses.",
        at: now.subtract(const Duration(minutes: 10)),
      ),
    ];
    _officialComments['seed-1'] = [
      Comment(
        id: 'seed-1-official',
        author: cityHall,
        body: "Gràcies, Laia, i als 6 veïns que ho heu confirmat. Hem afegit aquest punt a la ruta de demà.",
        createdAt: now.subtract(const Duration(minutes: 9)),
        official: true,
      ),
    ];
    _updates['seed-2'] = [
      OfficialUpdate(
        stage: TicketStage.received,
        message: "Hem rebut la queixa i l'hem passada a la Guàrdia Urbana.",
        at: now.subtract(const Duration(hours: 1, minutes: 50)),
      ),
      OfficialUpdate(
        stage: TicketStage.inProgress,
        message: 'La Guàrdia Urbana farà controls de soroll aquest cap de setmana a la plaça.',
        at: now.subtract(const Duration(hours: 1)),
      ),
    ];
    _officialComments['seed-2'] = [
      Comment(
        id: 'seed-2-official',
        author: cityHall,
        body: 'Recordem que a partir de les 23 h cal respectar el descans dels veïns. '
            'Divendres hi haurà controls a la plaça.',
        createdAt: now.subtract(const Duration(minutes: 55)),
        official: true,
      ),
    ];
  }

  void _buildSeed() {
    final now = DateTime.now();
    _seedTickets(now);

    _addSeedReport(
      _seedIncident(
          'seed-1',
          IncidentType.contenidorPle,
          const LatLng(41.6106, 0.6331),
          const Duration(minutes: 25),
          'u1',
          'Contenidor de rebuig desbordat des de diumenge. Hi ha bosses a terra.',
          6),
      likes: 11,
      comments: 3,
    );
    _addSeedReport(
      _seedIncident('seed-2', IncidentType.altres, const LatLng(41.6152, 0.6265), const Duration(hours: 2),
          'u2', 'Cada divendres i dissabte hi ha música alta fins a les 3 a la plaça.', 14),
      likes: 9,
      comments: 12,
    );
    _seedPosts.add(Post(
      id: 'seed-3',
      author: _neighbours[2],
      kind: PostKind.statsShare,
      createdAt: now.subtract(const Duration(hours: 4)),
      text: 'Setmana sense cotxe! El L5 ja és casa meva 🚌',
      stats: const ActivityStats(busTrips: 12, recycledKg: 4.2, reports: 1, resolvedReports: 1),
      likeCount: 23,
      commentCount: 4,
    ));
    _addSeedReport(
      _seedIncident(
          'seed-4',
          IncidentType.enllumenat,
          const LatLng(41.6235, 0.6189),
          const Duration(hours: 7),
          'u5',
          'Tres fanals apagats al camí del parc. De nit no s\'hi veu res.',
          3),
      likes: 15,
      comments: 2,
    );
    _seedPosts.add(Post(
      id: 'seed-5',
      author: _neighbours[3],
      kind: PostKind.achievement,
      createdAt: now.subtract(const Duration(hours: 20)),
      text:
          'La marquesina de la parada de Rambla Ferran ja està arreglada. Gràcies als 9 veïns que la vau confirmar!',
      likeCount: 31,
      commentCount: 5,
    ));
    _addSeedReport(
      _seedIncident('seed-6', IncidentType.calcada, const LatLng(41.6140, 0.6290), const Duration(hours: 26),
          'u6', 'Forat a la vorera just davant de l\'escola. Algú ja ha ensopegat.', 8),
      likes: 19,
      comments: 6,
    );
    _seedPosts.add(Post(
      id: 'seed-7',
      author: _neighbours[6],
      kind: PostKind.statsShare,
      createdAt: now.subtract(const Duration(hours: 30)),
      text: 'Primer mes reciclant de veritat. Ja no hi ha volta enrere ♻️',
      stats: const ActivityStats(busTrips: 4, recycledKg: 9.8, reports: 2, resolvedReports: 1),
      likeCount: 17,
      commentCount: 2,
    ));
  }

  /// Publicacions més antigues perquè el scroll no s'acabi.
  List<Post> _generated() {
    const texts = [
      (IncidentType.contenidorTrencat, 'La tapa del contenidor groc està trencada i no tanca.'),
      (IncidentType.residusFora, 'Mobles abandonats al costat dels contenidors.'),
      (IncidentType.paradaMalmesa, 'El banc de la parada està trencat, la gent gran no pot seure.'),
      (IncidentType.paradaSenseInfo, 'La pantalla d\'horaris fa dies que no funciona.'),
      (IncidentType.abocament, 'Runa abocada al descampat del final del carrer.'),
      (IncidentType.enllumenat, 'Fanal que parpelleja tota la nit.'),
      (IncidentType.calcada, 'Rajoles aixecades per les arrels dels arbres.'),
    ];
    final list = <Post>[];
    for (var i = 0; i < _maxGenerated; i++) {
      final id = 'gen-$i';
      final author = _neighbours[i % _neighbours.length];
      final ago = Duration(hours: 36 + i * 5);
      if (i % 4 == 3) {
        list.add(Post(
          id: id,
          author: author,
          kind: PostKind.statsShare,
          createdAt: DateTime.now().subtract(ago),
          stats: ActivityStats(
            busTrips: 3 + i % 9,
            recycledKg: 2.0 + (i % 7) * 1.3,
            reports: i % 3,
            resolvedReports: i % 2,
          ),
          likeCount: 5 + (i * 7) % 30,
          commentCount: i % 4,
        ));
        continue;
      }
      final (type, text) = texts[i % texts.length];
      final incident = _seedIncidents[id] ??
          _seedIncident(
            id,
            type,
            LatLng(_lleida.latitude + ((i * 37) % 40 - 20) / 1000,
                _lleida.longitude + ((i * 53) % 40 - 20) / 1000),
            ago,
            author.id,
            text,
            (i * 3) % 12,
            status: i % 5 == 0 ? IncidentStatus.resolta : IncidentStatus.oberta,
          );
      list.add(_postFromIncident(incident).copyWith(
        likeCount: 2 + (i * 11) % 25,
        commentCount: i % 5,
      ));
    }
    return list;
  }
}
