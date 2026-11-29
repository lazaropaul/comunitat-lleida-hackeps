import '../../features/feed/data/feed_repository.dart';
import '../../features/feed/models/action_outcome.dart';
import '../../features/feed/models/civic_action.dart';
import '../../features/feed/models/monthly_wrap.dart';
import '../../features/feed/models/reward.dart';
import '../../features/feed/models/user_profile.dart';
import '../../models/incident.dart';
import 'api_client.dart';

/// Punts, rànquings, reptes i premis al backend: els punts els calcula ell
/// (docs/integration-contract.md, secció 2) i l'app mostra el que respon.
///
/// | Mètode | API |
/// |---|---|
/// | [registerAction] | `POST /actions`; les automàtiques, `GET /me/actions` |
/// | [pointsStatus], [balance] | `GET /me/points` |
/// | [weeklyStats] | `GET /me/stats/weekly` |
/// | [monthlyWrap] | `GET /me/wrap/monthly` |
/// | [barriRanking] | `GET /rankings/neighborhoods` |
/// | [neighbourRanking] | `GET /rankings/users?scope=neighborhood\|city` |
/// | [dailyChallenge] | `GET /challenges/today` |
/// | [rewards] | `GET /rewards` |
/// | [vouchers] | `GET /me/vouchers` |
/// | [redeem] | `POST /rewards/{id}/redeem` |
///
/// Sense sessió (401) o abans d'acabar el registre (403 `onboarding_required`)
/// el que és personal torna valors neutres (0 punts, cap val…), perquè el
/// feed es pugui obrir igualment; els rànquings, el repte i els premis són
/// públics.
class ApiGamificationRepository implements GamificationRepository {
  ApiGamificationRepository(this._api, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final ApiClient _api;
  final DateTime Function() _clock;

  /// Una acció automàtica es busca entre les d'aquest marge (el servidor
  /// l'acaba de donar, en la mateixa transacció que la incidència o el vot).
  static const automaticWindow = Duration(minutes: 2);

  /// Els premis automàtics que ja s'han mostrat, per no mostrar-ne cap dues vegades.
  final _seen = <String>{};

  static const _rankingDays = '30';

  bool _isNeutral(ApiException e) => e.statusCode == 401 || e.statusCode == 403;

  /// Sense sessió o sense perfil, [neutral] en lloc d'un error.
  Future<T> _personal<T>(Future<T> Function() call, T neutral) async {
    try {
      return await call();
    } on ApiException catch (e) {
      if (_isNeutral(e)) return neutral;
      rethrow;
    }
  }

  static int _int(Object? v) => (v as num?)?.toInt() ?? 0;

  // ---------------------------------------------------------------- accions

  @override
  Future<ActionOutcome?> registerAction(CivicActionType action, {String? qrCode}) async {
    if (action.isAutomatic) return _automaticOutcome(action);
    final body = await _api.post('/actions', {
      'action': action.apiName,
      if (qrCode != null && qrCode.trim().isNotEmpty) 'qr_code': qrCode.trim(),
    }) as Map<String, dynamic>;
    return ActionOutcome.fromJson(body);
  }

  /// El servidor ja ha donat els punts de reportar, confirmar o la incidència
  /// resolta: es busca l'últim premi d'aquest tipus que encara no s'ha mostrat.
  Future<ActionOutcome?> _automaticOutcome(CivicActionType action) async {
    final List items;
    try {
      final body = await _api.get('/me/actions', query: {'limit': '5'}) as Map<String, dynamic>;
      items = body['items'] as List? ?? const [];
    } on ApiException {
      return null; // els punts ja hi són; només no es pot mostrar el detall
    }
    final since = _clock().subtract(automaticWindow);
    for (final json in items) {
      final outcome = ActionOutcome.fromJson(json as Map<String, dynamic>);
      if (outcome == null || outcome.action != action) continue;
      if (outcome.occurredAt.isBefore(since)) break; // la llista va de la més nova a la més antiga
      if (!_seen.add('${action.apiName}@${outcome.occurredAt.toIso8601String()}')) continue;
      return outcome;
    }
    return null;
  }

  @override
  Future<PointsStatus> pointsStatus() => _personal(() async {
        final body = await _api.get('/me/points') as Map<String, dynamic>;
        return PointsStatus.fromJson(body);
      }, PointsStatus.zero);

  @override
  Future<int> balance() async => (await pointsStatus()).balance;

  // ---------------------------------------------------------------- estadístiques

  @override
  Future<ActivityStats> weeklyStats() => _personal(() async {
        final body = await _api.get('/me/stats/weekly') as Map<String, dynamic>;
        return ActivityStats.fromJson(body);
      }, const ActivityStats(busTrips: 0, recycledKg: 0, reports: 0, resolvedReports: 0));

  @override
  Future<MonthlyWrap> monthlyWrap() {
    final now = _clock();
    return _personal(
      () async => MonthlyWrap.fromJson(await _api.get('/me/wrap/monthly') as Map<String, dynamic>),
      MonthlyWrap(
        month: DateTime(now.year, now.month),
        stats: const ActivityStats(busTrips: 0, recycledKg: 0, reports: 0, resolvedReports: 0),
        points: 0,
        kudosReceived: 0,
        longestStreak: 0,
        topCategory: IncidentType.altres,
        favouriteStop: '',
        neighborhood: 'Lleida',
        topPercent: 100,
        archetype: '',
        archetypeDescription: '',
      ),
    );
  }

  // ---------------------------------------------------------------- rànquings

  @override
  Future<List<BarriScore>> barriRanking() => _personal(() async {
        final body = await _api.get('/rankings/neighborhoods', query: {'days': _rankingDays})
            as Map<String, dynamic>;
        return [
          for (final json in body['items'] as List)
            BarriScore(
              neighborhood: json['neighborhood'] as String,
              points: _int(json['points']),
              activeNeighbours: _int(json['active_neighbours']),
            ),
        ];
      }, const []);

  @override
  Future<List<NeighbourScore>> neighbourRanking({bool cityWide = false}) async {
    try {
      final body = await _api.get('/rankings/users', query: {
        'scope': cityWide ? 'city' : 'neighborhood',
        'days': _rankingDays,
        'limit': '50',
      }) as Map<String, dynamic>;
      final list = [for (final json in body['items'] as List) _score(json as Map<String, dynamic>)];
      // Si quedo fora dels primers, surto igualment al final amb la meva posició.
      if (body['me'] case final Map<String, dynamic> me) {
        final mine = _score(me);
        if (!list.any((s) => s.user.id == mine.user.id)) list.add(mine);
      }
      return list;
    } on ApiException catch (e) {
      // Sense sessió (o sense barri) no hi ha "el meu barri".
      if (_isNeutral(e) || e.code == 'neighborhood_required') return const [];
      rethrow;
    }
  }

  NeighbourScore _score(Map<String, dynamic> json) => NeighbourScore(
        user: _user(json['user'] as Map<String, dynamic>),
        points: _int(json['points']),
        position: _int(json['position']),
      );

  /// Un `AuthorSummary` de l'API.
  UserSummary _user(Map<String, dynamic> json) => UserSummary(
        id: '${json['id']}',
        username: json['username'] as String? ?? '',
        displayName: json['display_name'] as String?,
        avatarUrl: _api.resolveUrl(json['avatar_url'] as String?),
        neighborhood: json['neighborhood'] as String?,
      );

  @override
  Future<DailyChallenge> dailyChallenge() async {
    final body = await _api.get('/challenges/today') as Map<String, dynamic>;
    return DailyChallenge(
      // Un repte d'una acció que aquesta versió no coneix es mostra com el de confirmar.
      action: CivicActionApi.fromApi(body['action'] as String?) ?? CivicActionType.confirmReport,
      goal: _int(body['goal']),
      progress: _int(body['progress']),
      rewardPoints: _int(body['reward_points']),
    );
  }

  // ---------------------------------------------------------------- premis

  static Reward _reward(Map<String, dynamic> json) => Reward(
        id: '${json['id']}',
        shop: json['shop'] as String,
        title: json['title'] as String,
        cost: _int(json['cost']),
        neighborhood: json['neighborhood'] as String? ?? 'Lleida',
        kind: RewardKind.values.asNameMap()[json['kind']] ?? RewardKind.food,
      );

  static Voucher _voucher(Map<String, dynamic> json) {
    DateTime? date(String key) => json[key] == null ? null : DateTime.parse(json[key] as String);
    return Voucher(
      code: json['code'] as String,
      reward: _reward(json['reward'] as Map<String, dynamic>),
      createdAt: date('created_at')!,
      expiresAt: date('expires_at'),
      usedAt: date('used_at'),
    );
  }

  @override
  Future<List<Reward>> rewards() async {
    final body = await _api.get('/rewards') as Map<String, dynamic>;
    return [for (final json in body['items'] as List) _reward(json as Map<String, dynamic>)];
  }

  @override
  Future<List<Voucher>> vouchers() => _personal(() async {
        final body = await _api.get('/me/vouchers') as Map<String, dynamic>;
        return [for (final json in body['items'] as List) _voucher(json as Map<String, dynamic>)];
      }, const []);

  @override
  Future<Voucher> redeem(String rewardId) async =>
      _voucher(await _api.post('/rewards/${Uri.encodeComponent(rewardId)}/redeem') as Map<String, dynamic>);
}
