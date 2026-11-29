import 'dart:typed_data';

import '../../features/feed/data/feed_repository.dart';
import '../../features/feed/data/mock_perspectives.dart';
import '../../features/feed/models/barri_flow.dart';
import '../../features/feed/models/civic_action.dart';
import '../../features/feed/models/monthly_wrap.dart';
import '../../features/feed/models/official_update.dart';
import '../../features/feed/models/perspective.dart';
import '../../features/feed/models/post.dart';
import '../../features/feed/models/user_profile.dart';
import '../../models/incident.dart';
import '../incident_repository.dart';
import 'api_client.dart';

/// La part social del feed, al backend (docs/integration-contract.md, secció 1).
///
/// | Mètode | API |
/// |---|---|
/// | [currentUser] | `GET /me` + `GET /users/{username}` (comptadors) + `GET /me/points` |
/// | [fetchFeed] | `GET /posts?scope=…` (incidències i publicacions barrejades) |
/// | [setLike] | publicacions: `POST`/`DELETE /shares/{id}/like`; incidències: el vot de suport |
/// | [setSupport] | `PUT /reports/{id}/vote`, a través del repositori del mapa |
/// | [perspectives] | `GET /reports/{id}/perspectives` (escrites per la IA) |
/// | [comments], [addComment], [editComment], [deleteComment] | `/reports/{id}/comments` |
/// | [userProfile] | `GET /users/by-id/{id}` |
/// | [userPosts] | `GET /users/{username}/posts` |
/// | [setFollow] | `POST`/`DELETE /users/{username}/follow` |
/// | [activeNeighbours] | `GET /users/active` |
/// | [publishStats], [publishWrap] | `POST /shares` |
/// | [addOfficialUpdate] | `POST /reports/{id}/updates` (només l'Ajuntament) + `POST /reports/{id}/photos` (foto de prova) |
/// | [reportFlows] | encara no hi és al backend: llista buida |
///
/// Sense sessió, el feed es llegeix igualment com a convidat ([guest]).
class ApiFeedRepository implements FeedRepository {
  /// [incidents] és el mateix repositori que fa servir el mapa: votar des del
  /// feed hi passa, i així el mapa veu els mateixos vots.
  /// [signedIn] diu si hi ha sessió; si no es dona, es pregunta al backend.
  ApiFeedRepository(this._api, {required IncidentRepository incidents, bool Function()? signedIn})
      : _incidents = incidents,
        _signedIn = signedIn;

  final ApiClient _api;
  final IncidentRepository _incidents;
  final bool Function()? _signedIn;

  /// Qui mira el feed sense haver iniciat sessió.
  static const guest = UserSummary(id: '', username: 'convidat');
  static bool isGuest(UserSummary user) => user.id.isEmpty;

  static const _pageSize = '20';

  UserSummary? _me;

  /// Nom d'usuari de cada id vist: seguir i les publicacions d'un perfil van per nom.
  final _usernames = <String, String>{};

  /// Les publicacions (`shares`) vistes; la resta de posts són incidències.
  final _shareIds = <String>{};

  bool get _isSignedIn => _signedIn?.call() ?? true;

  // ---------------------------------------------------------------- usuaris

  @override
  Future<UserProfile> currentUser() async {
    final me = await _meSummary();
    if (me == null) {
      return const UserProfile(summary: guest, points: 0, streakDays: 0, streakFreezes: 0, actionsToday: 0);
    }

    final results = await Future.wait([
      _api.get('/users/${Uri.encodeComponent(me.username)}'),
      _optional('/me/points'),
      _optional('/me/stats/weekly'),
    ]);
    final profile = results[0] as Map<String, dynamic>;
    final points = results[1] as Map<String, dynamic>? ?? const {};
    final week = results[2] as Map<String, dynamic>?;
    final summary = _me = _user(profile);
    return UserProfile(
      summary: summary,
      points: _int(points['points']),
      streakDays: _int(points['streak_days']),
      streakFreezes: _int(points['streak_freezes']),
      actionsToday: _int(points['actions_today']),
      followers: _int(profile['follower_count']),
      following: _int(profile['following_count']),
      reportsCount: _int(profile['report_count']),
      weekStats: week == null ? null : _tryParse(() => ActivityStats.fromJson(week)),
    );
  }

  /// El perfil propi segons `GET /me`, o null si no hi ha sessió (o encara
  /// no ha triat nom d'usuari).
  Future<UserSummary?> _meSummary() async {
    if (!_isSignedIn) return _me = null;
    try {
      final me = await _api.get('/me') as Map<String, dynamic>;
      final user = me['user'] as Map<String, dynamic>?;
      return _me = (me['needs_onboarding'] == true || user == null) ? null : _user(user);
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) return _me = null;
      rethrow;
    }
  }

  /// Endpoints de la part de punts, que potser encara no hi són: si fallen, null.
  Future<Map<String, dynamic>?> _optional(String path) async {
    try {
      return await _api.get(path) as Map<String, dynamic>?;
    } on ApiException {
      return null;
    }
  }

  @override
  Future<UserProfile> userProfile(String userId) async {
    if (_me == null && _isSignedIn) {
      try {
        await _meSummary(); // per saber si és el perfil propi
      } on ApiException {
        // Si /me falla, es pot mirar igualment el perfil d'un altre.
      }
    }
    if (userId == _me?.id) return currentUser();
    final profile = await _api.get('/users/by-id/${Uri.encodeComponent(userId)}') as Map<String, dynamic>;
    final week = profile['week_stats'];
    return UserProfile(
      summary: _user(profile),
      // El perfil públic porta els punts, la ratxa i l'activitat de la setmana
      // (`level` es calcula dels punts, com a l'app: Levels.progressFor). Un
      // backend anterior no els dona: llavors 0 i sense activitat.
      points: _int(profile['points']),
      streakDays: _int(profile['streak_days']),
      streakFreezes: 0,
      actionsToday: 0,
      followers: _int(profile['follower_count']),
      following: _int(profile['following_count']),
      reportsCount: _int(profile['report_count']),
      isFollowedByMe: profile['is_following'] as bool? ?? false,
      weekStats: week is Map<String, dynamic> ? _tryParse(() => ActivityStats.fromJson(week)) : null,
    );
  }

  @override
  Future<List<Post>> userPosts(String userId) async {
    final username = await _usernameOf(userId);
    final all = <Post>[];
    String? cursor;
    do {
      final page = await _page('/users/${Uri.encodeComponent(username)}/posts', cursor: cursor);
      all.addAll(page.posts);
      cursor = page.nextCursor;
    } while (cursor != null && all.length < 60);
    return all;
  }

  @override
  Future<void> setFollow(String userId, {required bool value}) async {
    final path = '/users/${Uri.encodeComponent(await _usernameOf(userId))}/follow';
    await (value ? _api.post(path) : _api.delete(path));
  }

  Future<String> _usernameOf(String userId) async {
    if (_usernames[userId] case final name?) return name;
    final profile = await _api.get('/users/by-id/${Uri.encodeComponent(userId)}') as Map<String, dynamic>;
    return _user(profile).username;
  }

  @override
  Future<List<UserSummary>> activeNeighbours() async {
    final body = await _api.get('/users/active', query: {'hours': '24', 'limit': '20'}) as Map<String, dynamic>;
    return [
      for (final u in body['items'] as List)
        if (_user(u as Map<String, dynamic>) case final user when user.id != _me?.id) user,
    ];
  }

  // ---------------------------------------------------------------- feed

  @override
  Future<FeedPage> fetchFeed({required FeedScope scope, String? cursor}) async {
    // "Seguint" sense compte: no segueixes ningú.
    if (scope == FeedScope.following && !_isSignedIn) return const FeedPage(posts: []);
    try {
      return await _page('/posts', cursor: cursor, query: {'scope': scope.name});
    } on ApiException catch (e) {
      // Sense sessió, o sense barri: no hi ha res a mostrar en aquest àmbit.
      final empty = (scope == FeedScope.following && (e.statusCode == 401 || e.statusCode == 403)) ||
          e.code == 'neighborhood_required';
      if (empty) return const FeedPage(posts: []);
      rethrow;
    }
  }

  Future<FeedPage> _page(String path, {String? cursor, Map<String, String> query = const {}}) async {
    final body = await _api.get(path, query: {
      ...query,
      'limit': _pageSize,
      if (cursor != null) 'cursor': cursor,
    }) as Map<String, dynamic>;
    return FeedPage(
      posts: [
        for (final item in body['items'] as List)
          if (_post(item as Map<String, dynamic>) case final post?) post,
      ],
      nextCursor: body['next_cursor'] as String?,
    );
  }

  /// `{"type": "report", "report": …}` o `{"type": "share", "share": …}`.
  /// Un tipus que aquesta versió de l'app no coneix se salta.
  Post? _post(Map<String, dynamic> item) => switch (item['type']) {
        'report' => _reportPost(item['report'] as Map<String, dynamic>),
        'share' => _sharePost(item['share'] as Map<String, dynamic>),
        _ => null,
      };

  Post _reportPost(Map<String, dynamic> r) {
    final incident = Incident.fromApi(r, resolveUrl: _api.resolveUrl);
    final description = incident.description.trim();
    return Post(
      id: incident.id,
      // A la capçalera es mostra el barri de la incidència (o, si no en té, el de l'autor).
      author: _user(r['author'] as Map<String, dynamic>, neighborhood: r['neighborhood'] as String?),
      kind: PostKind.report,
      createdAt: incident.createdAt,
      text: description.isEmpty ? null : description,
      incident: incident,
      // No se n'inventa cap: el panell les demana al backend quan s'obre ([perspectives])
      // i, fins llavors, la capçalera diu "Toca per veure-ho".
      perspectives: const [],
      likeCount: _int(r['like_count']),
      likedByMe: r['liked_by_me'] as bool? ?? false,
      commentCount: _int(r['comment_count']),
      updates: [for (final u in r['updates'] as List? ?? const []) _update(u as Map<String, dynamic>)],
    );
  }

  static OfficialUpdate _update(Map<String, dynamic> u) => OfficialUpdate(
        stage: TicketStage.fromApi(u['stage'] as String),
        message: u['message'] as String,
        at: DateTime.parse(u['created_at'] as String).toLocal(),
      );

  Post _sharePost(Map<String, dynamic> s) {
    final id = s['id'] as String;
    _shareIds.add(id);
    final payload = s['payload'] as Map<String, dynamic>? ?? const {};
    final kind = switch (s['kind']) {
      'stats' => PostKind.statsShare,
      'wrap' => PostKind.wrapShare,
      _ => PostKind.achievement,
    };
    return Post(
      id: id,
      author: _user(s['author'] as Map<String, dynamic>),
      kind: kind,
      createdAt: DateTime.parse(s['created_at'] as String).toLocal(),
      text: s['text'] as String?,
      stats: kind == PostKind.statsShare ? _tryParse(() => ActivityStats.fromJson(payload)) : null,
      wrap: kind == PostKind.wrapShare ? _tryParse(() => MonthlyWrap.fromJson(payload)) : null,
      likeCount: _int(s['like_count']),
      likedByMe: s['liked_by_me'] as bool? ?? false,
    );
  }

  // ---------------------------------------------------------------- m'agrada i suport

  /// A les publicacions, el "m'agrada" de sempre. A les incidències, el
  /// m'agrada és el vot de suport (decisió del contracte).
  @override
  Future<void> setLike(String postId, {required bool value}) async {
    if (_shareIds.contains(postId)) {
      final path = '/shares/$postId/like';
      await (value ? _api.post(path) : _api.delete(path));
      return;
    }
    await _incidents.setVote(postId, _me?.id ?? '', value ? Vote.suport : null);
  }

  @override
  Future<Incident> setSupport(Post post, {required bool value}) =>
      _incidents.setVote(post.incident?.id ?? post.id, _me?.id ?? '', value ? Vote.suport : null);

  // ---------------------------------------------------------------- comentaris

  /// Les publicacions (estadístiques, resum del mes) no tenen comentaris al backend.
  @override
  Future<Perspectives> perspectives(String postId) async {
    final body = await _api.get('/reports/${Uri.encodeComponent(postId)}/perspectives') as Map<String, dynamic>;
    return Perspectives.fromJson(body);
  }

  @override
  Future<List<Comment>> comments(String postId) async {
    if (_shareIds.contains(postId)) return const [];
    final all = <Comment>[];
    String? cursor;
    do {
      final body = await _api.get('/reports/$postId/comments', query: {
        'limit': '50',
        if (cursor != null) 'cursor': cursor,
      }) as Map<String, dynamic>;
      all.addAll([for (final c in body['items'] as List) _comment(c as Map<String, dynamic>)]);
      cursor = body['next_cursor'] as String?;
    } while (cursor != null && all.length < 500);
    return all;
  }

  @override
  Future<Comment> addComment(String postId, String body) async =>
      _comment(await _api.post('/reports/$postId/comments', {'body': body}) as Map<String, dynamic>);

  @override
  Future<Comment> editComment(String postId, String commentId, String body) async => _comment(
      await _api.patch('/reports/$postId/comments/$commentId', {'body': body}) as Map<String, dynamic>);

  @override
  Future<void> deleteComment(String postId, String commentId) =>
      _api.delete('/reports/$postId/comments/$commentId');

  Comment _comment(Map<String, dynamic> c) => Comment(
        id: c['id'] as String,
        author: _user(c['author'] as Map<String, dynamic>),
        body: c['body'] as String,
        createdAt: DateTime.parse(c['created_at'] as String).toLocal(),
        editedAt: switch (c['edited_at']) { final String at => DateTime.parse(at).toLocal(), _ => null },
        official: c['is_official'] as bool? ?? false,
      );

  // ---------------------------------------------------------------- publicar

  @override
  Future<Post> publishStats(ActivityStats stats, {String? text}) => _share({
        'kind': 'stats',
        if (text != null && text.trim().isNotEmpty) 'text': text.trim(),
        'payload': stats.toJson(),
      });

  @override
  Future<Post> publishWrap(MonthlyWrap wrap) => _share({'kind': 'wrap', 'payload': wrapToJson(wrap)});

  Future<Post> _share(Map<String, dynamic> body) async =>
      _sharePost(await _api.post('/shares', body) as Map<String, dynamic>);

  /// El mateix JSON que `GET /me/wrap/monthly` (i que llegeix `MonthlyWrap.fromJson`).
  static Map<String, dynamic> wrapToJson(MonthlyWrap w) => {
        'month': '${w.month.year.toString().padLeft(4, '0')}-${w.month.month.toString().padLeft(2, '0')}-01',
        'stats': w.stats.toJson(),
        'points': w.points,
        'kudos_received': w.kudosReceived,
        'longest_streak': w.longestStreak,
        'top_category': w.topCategory.name,
        'favourite_stop': w.favouriteStop,
        'neighborhood': w.neighborhood,
        'top_percent': w.topPercent,
        'archetype': w.archetype,
        'archetype_description': w.archetypeDescription,
      };

  // ---------------------------------------------------------------- Ajuntament

  /// Canvia la fase de la incidència i hi deixa el missatge. El backend ho
  /// permet només amb el permís `reports:moderate`.
  /// La foto de prova (per donar-la per resolta) es penja com una foto més de
  /// la incidència; si no es pot penjar, la resposta ja queda desada igualment.
  @override
  Future<void> addOfficialUpdate(String postId, TicketStage stage, String message, {Uint8List? photo}) async {
    await _api.post('/reports/$postId/updates', {'stage': stage.apiName, 'message': message});
    if (photo == null) return;
    try {
      await _api.upload('/reports/$postId/photos', 'files', [(photo, 'prova.jpg')]);
    } on ApiException {
      // Millor la resposta sense foto que perdre-la.
    }
  }

  /// El backend encara no guarda l'històric de qui reporta on: el panell fa
  /// servir només les incidències d'ara (les afegeix el controlador).
  @override
  Future<List<BarriFlow>> reportFlows() async => const [];

  // ---------------------------------------------------------------- JSON

  /// `UserSummary`, `AuthorSummary`, `UserProfile` o `ProfileResponse` del backend.
  UserSummary _user(Map<String, dynamic> j, {String? neighborhood}) {
    final id = j['id'] as String;
    final username = j['username'] as String;
    _usernames[id] = username;
    return UserSummary(
      id: id,
      username: username,
      displayName: j['display_name'] as String?,
      avatarUrl: _api.resolveUrl(j['avatar_url'] as String?),
      neighborhood: neighborhood ?? j['neighborhood'] as String?,
    );
  }

  static int _int(Object? value) => (value as num?)?.toInt() ?? 0;

  /// Un `payload` que no s'entén no ha de tombar tot el feed.
  static T? _tryParse<T>(T Function() parse) {
    try {
      return parse();
    } catch (_) {
      return null;
    }
  }
}
