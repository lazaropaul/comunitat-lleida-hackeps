import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lleida_civic/data/api/api_client.dart';
import 'package:lleida_civic/data/api/api_feed_repository.dart';
import 'package:lleida_civic/data/api/api_incident_repository.dart';
import 'package:lleida_civic/features/feed/feed.dart';
import 'package:lleida_civic/models/incident.dart';

// JSON as docs/integration-contract.md (section 1) describes it.

Map<String, dynamic> author(String id, String username, {String? neighborhood}) => {
      'id': id,
      'username': username,
      'display_name': username.toUpperCase(),
      'avatar_url': null,
      'neighborhood': neighborhood,
    };

Map<String, dynamic> report({String id = 'r1', List<Map<String, dynamic>> updates = const []}) => {
      'id': id,
      'title': 'Contenidor ple',
      'incident_type': 'contenidorPle',
      'category': 'bins',
      'status': 'in_progress',
      'latitude': 41.6176,
      'longitude': 0.62,
      'poi_id': null,
      'address': null,
      'neighborhood': 'Cappont',
      'cover_photo_url': '/media/reports/r1/a.jpg',
      'like_count': 4,
      'no_support_count': 1,
      'comment_count': 2,
      'liked_by_me': true,
      'my_vote': 'support',
      'created_at': '2026-11-28T10:00:00Z',
      'author': author('u1', 'anna', neighborhood: 'Pardinyes'),
      'description': ' Desborda ',
      'updates': updates,
    };

Map<String, dynamic> update(String stage, String message) => {
      'id': 'up-$stage',
      'stage': stage,
      'message': message,
      'created_at': '2026-11-28T11:00:00Z',
      'author': author('staff', 'ajuntament'),
    };

Map<String, dynamic> share({String id = 's1', String kind = 'stats', Object? payload, int likes = 3}) => {
      'id': id,
      'kind': kind,
      'text': 'Setmana sense cotxe',
      'payload': payload ??
          {'bus_trips': 12, 'recycled_kg': 4.2, 'reports': 1, 'resolved_reports': 1},
      'author': author('u2', 'jordi', neighborhood: 'Centre Històric'),
      'like_count': likes,
      'liked_by_me': false,
      'created_at': '2026-11-28T12:00:00Z',
    };

Map<String, dynamic> wrapJson() => {
      'month': '2026-11-01',
      'stats': {'bus_trips': 27, 'recycled_kg': 21.9, 'reports': 5, 'resolved_reports': 5},
      'points': 480,
      'kudos_received': 48,
      'longest_streak': 12,
      'top_category': 'enllumenat',
      'favourite_stop': 'Av. Prat de la Riba',
      'neighborhood': 'Cappont',
      'top_percent': 8,
      'archetype': 'Guardiana de Cappont',
      'archetype_description': 'Detectes els problemes abans que ningú.',
    };

Map<String, dynamic> comment(String id, {bool official = false, String? editedAt}) => {
      'id': id,
      'body': 'Jo també ho he vist',
      'created_at': '2026-11-28T13:00:00Z',
      'author': author('u3', 'aina'),
      'can_delete': true,
      'can_edit': true,
      'edited_at': editedAt,
      'is_official': official,
    };

Map<String, dynamic> profileResponse(String id, String username) => {
      ...author(id, username, neighborhood: 'Cappont'),
      'bio': null,
      'created_at': '2026-11-01T00:00:00Z',
      'report_count': 7,
      'follower_count': 12,
      'following_count': 3,
      'is_me': false,
      'is_following': true,
      'follows_you': false,
    };

const meJson = {
  'needs_onboarding': false,
  'user': {
    'id': 'me',
    'username': 'mireia',
    'display_name': 'Mireia',
    'bio': null,
    'avatar_url': null,
    'neighborhood': 'Cappont',
    'created_at': '2026-11-01T00:00:00Z',
  },
  'permissions': ['reports:moderate'],
};

http.Response json(Object? body, [int status = 200]) => http.Response(jsonEncode(body), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  late List<http.Request> sent;
  late Map<String, http.Response Function(http.Request)> routes;
  late bool signedIn;

  ApiClient client() => ApiClient(
        baseUrl: 'http://api.test',
        token: () async => signedIn ? 'tok' : null,
        httpClient: MockClient((request) async {
          sent.add(request);
          final handler = routes['${request.method} ${request.url.path}'];
          return handler == null ? json({'detail': 'Not Found'}, 404) : handler(request);
        }),
      );

  ApiFeedRepository repo() {
    final api = client();
    return ApiFeedRepository(api, incidents: ApiIncidentRepository(api), signedIn: () => signedIn);
  }

  Map<String, dynamic> bodyOf(http.Request r) => jsonDecode(r.body) as Map<String, dynamic>;
  List<String> calls() => [for (final r in sent) '${r.method} ${r.url.path}'];

  setUp(() {
    sent = [];
    routes = {};
    signedIn = true;
  });

  group('currentUser', () {
    test('joins /me, the public profile counts and /me/points', () async {
      routes['GET /me'] = (_) => json(meJson);
      routes['GET /users/mireia'] = (_) => json(profileResponse('me', 'mireia'));
      routes['GET /me/points'] = (_) => json({
            'points': 130,
            'balance': 70,
            'level': 1,
            'next_level_points': 300,
            'streak_days': 4,
            'streak_freezes': 1,
            'actions_today': 2,
          });
      routes['GET /me/stats/weekly'] =
          (_) => json({'bus_trips': 3, 'recycled_kg': 2.4, 'reports': 1, 'resolved_reports': 0});

      final me = await repo().currentUser();

      expect(me.summary.id, 'me');
      expect(me.summary.username, 'mireia');
      expect(me.summary.neighborhood, 'Cappont');
      expect((me.points, me.streakDays, me.streakFreezes, me.actionsToday), (130, 4, 1, 2));
      expect((me.followers, me.following, me.reportsCount), (12, 3, 7));
      expect(me.weekStats!.busTrips, 3);
    });

    test('works with 0 points while /me/points is not deployed', () async {
      routes['GET /me'] = (_) => json(meJson);
      routes['GET /users/mireia'] = (_) => json(profileResponse('me', 'mireia'));

      final me = await repo().currentUser();
      expect(me.summary.id, 'me');
      expect((me.points, me.streakDays, me.actionsToday), (0, 0, 0));
      expect(me.weekStats, isNull);
    });

    test('signed out: a guest, without calling the backend', () async {
      signedIn = false;
      final me = await repo().currentUser();
      expect(ApiFeedRepository.isGuest(me.summary), isTrue);
      expect(sent, isEmpty);
    });

    test('a token without a profile yet (or rejected) is a guest too', () async {
      routes['GET /me'] = (_) => json({'needs_onboarding': true, 'permissions': []});
      expect(ApiFeedRepository.isGuest((await repo().currentUser()).summary), isTrue);

      routes['GET /me'] = (_) => json({'detail': 'invalid_token'}, 401);
      expect(ApiFeedRepository.isGuest((await repo().currentUser()).summary), isTrue);
    });
  });

  group('fetchFeed', () {
    test('reads reports and shares from /posts', () async {
      routes['GET /posts'] = (_) => json({
            'items': [
              {
                'type': 'report',
                'report': report(updates: [
                  update('open', 'Rebuda'),
                  update('in_progress', 'Hi anem demà'),
                ]),
              },
              {'type': 'share', 'share': share()},
              {'type': 'share', 'share': share(id: 's2', kind: 'wrap', payload: wrapJson())},
              {'type': 'poll', 'poll': {}}, // a type this version doesn't know
            ],
            'next_cursor': 'abc',
          });

      final page = await repo().fetchFeed(scope: FeedScope.explore);

      final q = sent.single.url.queryParameters;
      expect(q['scope'], 'explore');
      expect(q.containsKey('cursor'), isFalse);
      expect(page.nextCursor, 'abc');
      expect(page.posts, hasLength(3));

      final [r, s, w] = page.posts;
      expect(r.kind, PostKind.report);
      expect(r.text, 'Desborda');
      expect(r.author.username, 'anna');
      expect(r.author.neighborhood, 'Cappont'); // where the report is
      expect(r.incident!.type, IncidentType.contenidorPle);
      expect(r.incident!.photoUrl, 'http://api.test/media/reports/r1/a.jpg');
      expect(r.incident!.voteOf('me'), Vote.suport);
      expect((r.likeCount, r.likedByMe, r.commentCount), (4, true, 2));
      expect(r.perspectives, isEmpty); // none invented: the panel asks the backend
      expect([for (final u in r.updates) u.stage], [TicketStage.received, TicketStage.inProgress]);
      expect(r.stage, TicketStage.inProgress);
      expect(r.updates.last.message, 'Hi anem demà');

      expect(s.kind, PostKind.statsShare);
      expect(s.stats!.busTrips, 12);
      expect(s.text, 'Setmana sense cotxe');
      expect(s.likeCount, 3);

      expect(w.kind, PostKind.wrapShare);
      expect(w.wrap!.archetype, 'Guardiana de Cappont');
      expect(w.wrap!.topCategory, IncidentType.enllumenat);
    });

    test('passes the scope and the cursor', () async {
      routes['GET /posts'] = (_) => json({'items': [], 'next_cursor': null});
      final page = await repo().fetchFeed(scope: FeedScope.neighborhood, cursor: 'c2');
      expect(sent.single.url.queryParameters, containsPair('scope', 'neighborhood'));
      expect(sent.single.url.queryParameters, containsPair('cursor', 'c2'));
      expect(page.hasMore, isFalse);
    });

    test('following is empty when signed out; neighbourhood without one is empty', () async {
      signedIn = false;
      expect((await repo().fetchFeed(scope: FeedScope.following)).posts, isEmpty);
      expect(sent, isEmpty);

      routes['GET /posts'] = (_) => json({'detail': 'neighborhood_required'}, 422);
      expect((await repo().fetchFeed(scope: FeedScope.neighborhood)).posts, isEmpty);
    });

    test('a broken share payload does not break the feed', () async {
      routes['GET /posts'] = (_) => json({
            'items': [
              {'type': 'share', 'share': share(kind: 'wrap', payload: {'month': 'nope'})},
            ],
            'next_cursor': null,
          });
      final post = (await repo().fetchFeed(scope: FeedScope.explore)).posts.single;
      expect(post.kind, PostKind.wrapShare);
      expect(post.wrap, isNull);
    });
  });

  group('likes and support', () {
    test('share likes use /shares/{id}/like; report likes are the support vote', () async {
      routes['GET /posts'] = (_) => json({
            'items': [
              {'type': 'report', 'report': report()},
              {'type': 'share', 'share': share()},
            ],
            'next_cursor': null,
          });
      routes['POST /shares/s1/like'] = (_) => json({'liked': true, 'like_count': 4});
      routes['DELETE /shares/s1/like'] = (_) => json({'liked': false, 'like_count': 3});
      routes['PUT /reports/r1/vote'] =
          (_) => json({'my_vote': null, 'like_count': 3, 'no_support_count': 1});
      routes['GET /reports/r1'] = (_) => json(report());
      final r = repo();
      await r.fetchFeed(scope: FeedScope.explore);
      sent.clear();

      await r.setLike('s1', value: true);
      await r.setLike('s1', value: false);
      await r.setLike('r1', value: false);

      expect(calls(), ['POST /shares/s1/like', 'DELETE /shares/s1/like', 'PUT /reports/r1/vote', 'GET /reports/r1']);
      expect(bodyOf(sent[2]), {'vote': null});
    });

    test('setSupport votes through the incident repository', () async {
      routes['GET /posts'] = (_) => json({
            'items': [
              {'type': 'report', 'report': report()},
            ],
            'next_cursor': null,
          });
      routes['PUT /reports/r1/vote'] =
          (_) => json({'my_vote': 'support', 'like_count': 5, 'no_support_count': 1});
      routes['GET /reports/r1'] = (_) => json(report());
      final r = repo();
      final post = (await r.fetchFeed(scope: FeedScope.explore)).posts.single;

      final updated = await r.setSupport(post, value: true);

      expect(bodyOf(sent.firstWhere((q) => q.method == 'PUT')), {'vote': 'support'});
      expect(updated.supportCount, 5);
      expect(updated.voteOf('me'), Vote.suport);
    });
  });

  group('comments', () {
    test('lists every page, with official and edited comments', () async {
      routes['GET /reports/r1/comments'] = (q) => q.url.queryParameters['cursor'] == null
          ? json({'items': [comment('c1', official: true)], 'next_cursor': 'n'})
          : json({'items': [comment('c2', editedAt: '2026-11-28T14:00:00Z')], 'next_cursor': null});

      final list = await repo().comments('r1');

      expect([for (final c in list) c.id], ['c1', 'c2']);
      expect(list.first.official, isTrue);
      expect(list.first.edited, isFalse);
      expect(list.last.edited, isTrue);
      expect(list.last.author.username, 'aina');
    });

    test('add, edit and delete', () async {
      routes['POST /reports/r1/comments'] = (_) => json(comment('c9'), 201);
      routes['PATCH /reports/r1/comments/c9'] =
          (_) => json(comment('c9', editedAt: '2026-11-28T14:00:00Z'));
      routes['DELETE /reports/r1/comments/c9'] = (_) => http.Response('', 204);
      final r = repo();

      final added = await r.addComment('r1', 'Hola');
      final edited = await r.editComment('r1', 'c9', 'Hola!');
      await r.deleteComment('r1', 'c9');

      expect(added.id, 'c9');
      expect(edited.edited, isTrue);
      expect(bodyOf(sent[0]), {'body': 'Hola'});
      expect(bodyOf(sent[1]), {'body': 'Hola!'});
      expect(calls().last, 'DELETE /reports/r1/comments/c9');
    });

    test('editing someone else\'s comment is a readable error', () async {
      routes['PATCH /reports/r1/comments/c1'] = (_) => json({'detail': 'not_allowed'}, 403);
      routes['DELETE /reports/r1/comments/c1'] = (_) => json({'detail': 'comment_not_found'}, 404);
      await expectLater(repo().editComment('r1', 'c1', 'x'),
          throwsA(predicate((e) => '$e' == 'No tens permís per fer això')));
      await expectLater(repo().deleteComment('r1', 'c1'),
          throwsA(predicate((e) => '$e' == 'Aquest comentari ja no existeix')));
    });
  });

  group('users', () {
    test('userProfile reads /users/by-id', () async {
      routes['GET /me'] = (_) => json(meJson);
      routes['GET /users/by-id/u7'] = (_) => json(profileResponse('u7', 'carla'));

      final p = await repo().userProfile('u7');

      expect(p.summary.username, 'carla');
      expect((p.followers, p.following, p.reportsCount), (12, 3, 7));
      expect(p.isFollowedByMe, isTrue);
      // An older backend without points: 0, and no weekly activity.
      expect((p.points, p.streakDays, p.weekStats), (0, 0, null));
    });

    test("someone else's profile has their points, streak and week from the backend", () async {
      routes['GET /me'] = (_) => json(meJson);
      routes['GET /users/by-id/u7'] = (_) => json({
            ...profileResponse('u7', 'carla'),
            'points': 340,
            'level': 3,
            'streak_days': 5,
            'week_stats': {'bus_trips': 4, 'recycled_kg': 2.5, 'reports': 2, 'resolved_reports': 1},
          });

      final p = await repo().userProfile('u7');

      expect((p.points, p.streakDays), (340, 5));
      expect(Levels.progressFor(p.points).current.index, 3); // the same level the backend gives
      expect(
        (p.weekStats!.busTrips, p.weekStats!.recycledKg, p.weekStats!.reports, p.weekStats!.resolvedReports),
        (4, 2.5, 2, 1),
      );
    });

    test('userPosts and setFollow go by username, resolved by id once', () async {
      routes['GET /users/by-id/u7'] = (_) => json(profileResponse('u7', 'carla'));
      routes['GET /users/carla/posts'] = (_) => json({
            'items': [
              {'type': 'share', 'share': share()},
            ],
            'next_cursor': null,
          });
      routes['POST /users/carla/follow'] = (_) => json({'following': true, 'follower_count': 13});
      routes['DELETE /users/carla/follow'] = (_) => json({'following': false, 'follower_count': 12});
      final r = repo();

      expect(await r.userPosts('u7'), hasLength(1));
      await r.setFollow('u7', value: true);
      await r.setFollow('u7', value: false);

      expect(calls(), [
        'GET /users/by-id/u7',
        'GET /users/carla/posts',
        'POST /users/carla/follow',
        'DELETE /users/carla/follow',
      ]);
    });

    test('authors seen in the feed need no extra lookup to follow', () async {
      routes['GET /posts'] = (_) => json({
            'items': [
              {'type': 'report', 'report': report()},
            ],
            'next_cursor': null,
          });
      routes['POST /users/anna/follow'] = (_) => json({'following': true, 'follower_count': 1});
      final r = repo();
      await r.fetchFeed(scope: FeedScope.explore);
      await r.setFollow('u1', value: true);
      expect(calls(), ['GET /posts', 'POST /users/anna/follow']);
    });

    test('an unknown user is a readable error', () async {
      routes['GET /users/by-id/nope'] = (_) => json({'detail': 'user_not_found'}, 404);
      await expectLater(
          repo().userProfile('nope'), throwsA(predicate((e) => '$e' == 'Aquest usuari no existeix')));
    });

    test('activeNeighbours reads /users/active without me', () async {
      routes['GET /me'] = (_) => json(meJson);
      routes['GET /users/mireia'] = (_) => json(profileResponse('me', 'mireia'));
      routes['GET /users/active'] = (_) => json({
            'items': [
              {...author('u1', 'anna', neighborhood: 'Cappont'), 'is_following': false},
              {...author('me', 'mireia'), 'is_following': false},
            ],
          });
      final r = repo();
      await r.currentUser();

      final people = await r.activeNeighbours();

      expect(sent.last.url.queryParameters, {'hours': '24', 'limit': '20'});
      expect([for (final u in people) u.username], ['anna']);
      expect(people.single.neighborhood, 'Cappont');
    });
  });

  group('publishing and City Hall', () {
    test('publishStats and publishWrap post a share', () async {
      routes['POST /shares'] = (q) {
        final body = bodyOf(q);
        return json(share(id: 'new', kind: body['kind'] as String, payload: body['payload']), 201);
      };
      final r = repo();
      const stats = ActivityStats(busTrips: 2, recycledKg: 1.2, reports: 1, resolvedReports: 0);

      final statsPost = await r.publishStats(stats, text: ' Bona setmana ');
      final wrapPost = await r.publishWrap(MonthlyWrap.fromJson(wrapJson()));

      expect(bodyOf(sent[0]), {
        'kind': 'stats',
        'text': 'Bona setmana',
        'payload': {'bus_trips': 2, 'recycled_kg': 1.2, 'reports': 1, 'resolved_reports': 0},
      });
      expect(bodyOf(sent[1]), {'kind': 'wrap', 'payload': wrapJson()});
      expect(statsPost.kind, PostKind.statsShare);
      expect(statsPost.stats!.busTrips, 2);
      expect(wrapPost.wrap!.points, 480);

      // A published share can be liked straight away.
      routes['POST /shares/new/like'] = (_) => json({'liked': true, 'like_count': 1});
      await r.setLike('new', value: true);
      expect(calls().last, 'POST /shares/new/like');
    });

    test('addOfficialUpdate maps the ticket stage to the report status', () async {
      routes['POST /reports/r1/updates'] = (q) => json(update(bodyOf(q)['stage'] as String, 'ok'), 201);
      final r = repo();

      await r.addOfficialUpdate('r1', TicketStage.received, 'Rebuda');
      await r.addOfficialUpdate('r1', TicketStage.inProgress, 'Hi anem');
      await r.addOfficialUpdate('r1', TicketStage.resolved, 'Fet');

      expect([for (final q in sent) bodyOf(q)['stage']], ['open', 'in_progress', 'resolved']);
      expect(bodyOf(sent.last)['message'], 'Fet');
    });
  });

  group('FeedController with the backend', () {
    test('a signed-out guest still loads the explore feed and the stories row', () async {
      signedIn = false;
      routes['GET /posts'] = (_) => json({
            'items': [
              {'type': 'report', 'report': report()},
            ],
            'next_cursor': null,
          });
      routes['GET /users/active'] = (_) => json({
            'items': [
              {...author('u1', 'anna'), 'is_following': false},
            ],
          });
      final api = client();
      final c = FeedController(
        ApiFeedRepository(api, incidents: ApiIncidentRepository(api), signedIn: () => signedIn),
        game: DemoFeedRepository(incidents: ApiIncidentRepository(api), userId: Future.value('local')),
      );

      await c.load();

      expect(c.error, isNull);
      expect(c.isGuest, isTrue);
      expect(c.posts.single.id, 'r1');
      expect([for (final u in c.activeNeighbours) u.username], ['anna']);
      expect(sent.every((q) => !q.headers.containsKey('Authorization')), isTrue);

      await c.setScope(FeedScope.following);
      expect(c.posts, isEmpty);
    });
  });

  group('perspectives', () {
    Map<String, dynamic> body(String source) => {
          'items': [
            {'profile': 'night_woman', 'score': -2, 'comment': 'De nit no hi passa.'},
            {'profile': 'elderly', 'score': -1, 'comment': 'Risc de caure.'},
            {'profile': 'neighbour', 'score': -1, 'comment': 'Fa lleig.'},
            {'profile': 'shopkeeper', 'score': 0, 'comment': 'Poc canvi.'},
            {'profile': 'youth', 'score': 1, 'comment': 'Hi queden.'},
          ],
          'source': source,
        };

    test('GET /reports/{id}/perspectives, with the source', () async {
      routes['GET /reports/r1/perspectives'] = (_) => json(body('ai'));
      final p = await repo().perspectives('r1');
      expect(p.aiGenerated, isTrue);
      expect([for (final i in p.items) i.profile], [
        CitizenProfile.nightWoman,
        CitizenProfile.elderly,
        CitizenProfile.neighbour,
        CitizenProfile.shopkeeper,
        CitizenProfile.youth,
      ]);
      expect((p.items.first.score, p.items.first.comment), (-2, 'De nit no hi passa.'));

      routes['GET /reports/r1/perspectives'] = (_) => json(body('rules'));
      expect((await repo().perspectives('r1')).aiGenerated, isFalse);
    });

    test("an error is thrown, so the panel keeps what it had and retries later", () async {
      routes['GET /reports/r1/perspectives'] = (_) => json({'detail': 'report_not_found'}, 404);
      await expectLater(repo().perspectives('r1'), throwsA(isA<ApiException>()));
    });

    test('the controller asks once per report, and again after a failure', () async {
      signedIn = false; // a guest can read them too
      var fail = true;
      routes['GET /users/active'] = (_) => json({'items': []});
      routes['GET /reports/r1/perspectives'] =
          (_) => fail ? json({'detail': 'boom'}, 500) : json(body('ai'));
      routes['GET /posts'] = (_) => json({
            'items': [
              {'type': 'report', 'report': report()},
            ],
            'next_cursor': null,
          });
      final api = client();
      final c = FeedController(
        ApiFeedRepository(api, incidents: ApiIncidentRepository(api), signedIn: () => signedIn),
        game: DemoFeedRepository(incidents: ApiIncidentRepository(api), userId: Future.value('local')),
      );
      await c.load();
      final post = c.posts.single;
      // Until the panel is opened, no perspectives (none invented) and no request.
      expect(post.perspectives, isEmpty);
      bool asked(http.Request r) => r.url.path.endsWith('/perspectives');
      expect(sent.where(asked), isEmpty);

      await expectLater(c.perspectives(post), throwsA(isA<ApiException>()));
      fail = false;
      expect((await c.perspectives(post)).aiGenerated, isTrue);
      await c.perspectives(post);
      expect(sent.where(asked), hasLength(2));
    });
  });
}
