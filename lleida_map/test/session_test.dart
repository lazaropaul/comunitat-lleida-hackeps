import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lleida_civic/core/auth/auth_service.dart';
import 'package:lleida_civic/core/auth/login_prompt.dart';
import 'package:lleida_civic/core/auth/session_controller.dart';
import 'package:lleida_civic/data/api/api_client.dart';
import 'package:lleida_civic/features/account/onboarding_screen.dart';
import 'package:lleida_civic/features/account/signed_out_screen.dart';
import 'package:lleida_civic/l10n/l10n.dart';

/// Auth0 de mentida: recorda si hi ha sessió i dona un token fix.
class FakeAuth implements AuthService {
  FakeAuth({this.signedIn = false, this.failLogin = false});

  bool signedIn;
  bool failLogin;
  int logins = 0;
  int logouts = 0;

  @override
  Future<bool> restore() async => signedIn;

  @override
  Future<bool> login() async {
    logins++;
    if (failLogin) throw Exception('cancelled');
    return signedIn = true;
  }

  @override
  Future<void> logout() async {
    logouts++;
    signedIn = false;
  }

  @override
  Future<String?> accessToken() async => signedIn ? 'tok' : null;
}

http.Response json(Object? body, [int status = 200]) => http.Response(jsonEncode(body), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, dynamic> me({String username = 'mireia', List<String> permissions = const []}) => {
      'needs_onboarding': false,
      'user': {
        'id': 'me-id',
        'username': username,
        'display_name': 'Mireia',
        'bio': null,
        'avatar_url': null,
        'neighborhood': 'Cappont',
        'created_at': '2026-11-01T00:00:00Z',
      },
      'permissions': permissions,
    };

void main() {
  late List<http.Request> sent;
  late Map<String, http.Response Function(http.Request)> routes;

  SessionController session(FakeAuth? auth) => SessionController(
        auth: auth,
        api: ApiClient(
          baseUrl: 'http://api.test',
          token: auth?.accessToken,
          httpClient: MockClient((request) async {
            sent.add(request);
            final handler = routes['${request.method} ${request.url.path}'];
            if (request.headers['Authorization'] != 'Bearer tok') {
              return json({'detail': 'not_authenticated'}, 401);
            }
            return handler == null ? json({'detail': 'Not Found'}, 404) : handler(request);
          }),
        ),
      );

  setUp(() {
    sent = [];
    routes = {};
  });

  group('SessionController', () {
    test('without Auth0 it is always signed out (read-only)', () async {
      final s = session(null);
      await s.start();
      expect(s.status, SessionStatus.signedOut);
      expect(s.canSignIn, isFalse);
      await s.signIn();
      expect(s.isSignedIn, isFalse);
      expect(sent, isEmpty);
    });

    test('restores a previous session and keeps the permissions', () async {
      routes['GET /me'] = (_) => json(me(permissions: ['reports:moderate']));
      final s = session(FakeAuth(signedIn: true));
      await s.start();
      expect(s.status, SessionStatus.signedIn);
      expect(s.userId, 'me-id');
      expect(s.user!.neighborhood, 'Cappont');
      expect(s.isStaff, isTrue);
    });

    test('no previous session: signed out, without calling /me', () async {
      final s = session(FakeAuth());
      await s.start();
      expect(s.status, SessionStatus.signedOut);
      expect(s.userId, isNull);
      expect(sent, isEmpty);
    });

    test('first login → onboarding → PUT /me → signed in', () async {
      routes['GET /me'] = (_) => json({'needs_onboarding': true, 'permissions': []});
      routes['PUT /me'] = (_) => json(me(username: 'nova.vei'));
      final auth = FakeAuth();
      final s = session(auth);
      await s.start();

      await s.signIn();
      expect(auth.logins, 1);
      expect(s.status, SessionStatus.needsOnboarding);
      expect(s.userId, isNull);

      await s.completeOnboarding(username: '  Nova.Vei ', displayName: ' Nova ', neighborhood: 'Pardinyes');
      expect(jsonDecode(sent.last.body), {
        'username': 'nova.vei',
        'display_name': 'Nova',
        'neighborhood': 'Pardinyes',
      });
      expect(s.status, SessionStatus.signedIn);
      expect(s.user!.username, 'nova.vei');
      expect(s.isStaff, isFalse);
    });

    test('a taken username is an ApiException and keeps the onboarding', () async {
      routes['GET /me'] = (_) => json({'needs_onboarding': true, 'permissions': []});
      routes['PUT /me'] = (_) => json({'detail': 'username_taken'}, 409);
      final s = session(FakeAuth(signedIn: true));
      await s.start();
      await expectLater(s.completeOnboarding(username: 'paul'),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'username_taken')));
      expect(s.status, SessionStatus.needsOnboarding);
    });

    test('sign out forgets the user', () async {
      routes['GET /me'] = (_) => json(me(permissions: ['reports:moderate']));
      final auth = FakeAuth(signedIn: true);
      final s = session(auth);
      await s.start();
      await s.signOut();
      expect(auth.logouts, 1);
      expect(s.status, SessionStatus.signedOut);
      expect((s.user, s.isStaff), (null, false));
    });

    test('a failed or cancelled login stays signed out and says so', () async {
      final s = session(FakeAuth(failLogin: true));
      await s.start();
      await s.signIn();
      expect(s.status, SessionStatus.signedOut);
      expect(s.signInFailed, isTrue);
      expect(s.busy, isFalse);
    });

    test('if the backend refuses the new token, the login says it failed', () async {
      final auth = FakeAuth();
      final s = SessionController(
        auth: auth,
        api: ApiClient(
          baseUrl: 'http://api.test',
          token: auth.accessToken,
          httpClient: MockClient((request) async => json({'detail': 'invalid_token'}, 401)),
        ),
      );
      await s.start();
      await s.signIn();
      expect(s.status, SessionStatus.signedOut);
      expect(s.signInFailed, isTrue);
    });

    test('a token the backend refuses does not block public reads', () async {
      final api = ApiClient(
        baseUrl: 'http://api.test',
        token: () async => 'expired',
        httpClient: MockClient((request) async => request.headers.containsKey('Authorization')
            ? json({'detail': 'invalid_token'}, 401)
            : json({'items': []})),
      );
      expect(await api.get('/posts'), {'items': []});
      await expectLater(api.post('/reports', {}),
          throwsA(isA<ApiException>().having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)));
    });

    test('username rules are the backend ones', () {
      expect(SessionController.isValidUsername('paul.lleida'), isTrue);
      expect(SessionController.isValidUsername(' Paul_99 '), isTrue);
      expect(SessionController.isValidUsername('ab'), isFalse);
      expect(SessionController.isValidUsername('jordi solé'), isFalse);
      expect(SessionController.isValidUsername('a' * 31), isFalse);
    });
  });

  group('screens', () {
    Widget app(Widget home, {SessionController? s}) {
      final material = MaterialApp(
        locale: const Locale('ca'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: home,
      );
      return s == null ? material : SessionScope(session: s, child: material);
    }

    testWidgets('onboarding checks the username and shows when it is taken', (tester) async {
      var taken = true;
      routes['GET /me'] = (_) => json({'needs_onboarding': true, 'permissions': []});
      routes['PUT /me'] = (_) => taken ? json({'detail': 'username_taken'}, 409) : json(me(username: 'mireia2'));
      final s = session(FakeAuth(signedIn: true));
      await tester.runAsync(s.start);
      await tester.pumpWidget(app(OnboardingScreen(session: s)));

      await tester.enterText(find.byKey(const Key('onboarding-username')), 'no vàlid');
      await tester.tap(find.byKey(const Key('onboarding-save')));
      await tester.pump();
      expect(find.text('Només lletres sense accents, números, _ i . (de 3 a 30)'), findsOneWidget);
      expect(sent.where((r) => r.method == 'PUT'), isEmpty);

      await tester.enterText(find.byKey(const Key('onboarding-username')), 'mireia');
      await tester.tap(find.byKey(const Key('onboarding-save')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.text("Aquest nom d'usuari ja és d'algú altre"), findsOneWidget);
      expect(s.status, SessionStatus.needsOnboarding);

      taken = false;
      await tester.enterText(find.byKey(const Key('onboarding-username')), 'mireia2');
      await tester.tap(find.byKey(const Key('onboarding-save')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(s.status, SessionStatus.signedIn);
      expect(s.user!.username, 'mireia2');
    });

    testWidgets('the signed-out profile has a sign-in button', (tester) async {
      routes['GET /me'] = (_) => json(me());
      final auth = FakeAuth();
      final s = session(auth);
      await tester.runAsync(s.start);
      await tester.pumpWidget(app(SignedOutScreen(session: s)));

      expect(find.text('Uneix-te a la comunitat'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sign-in')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(auth.logins, 1);
      expect(s.isSignedIn, isTrue);
    });

    testWidgets('an action that needs login shows "Inicia sessió" when signed out', (tester) async {
      routes['GET /me'] = (_) => json(me());
      final auth = FakeAuth();
      final s = session(auth);
      await tester.runAsync(s.start);
      bool? allowed;
      await tester.pumpWidget(app(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => allowed = ensureSignedIn(context),
              child: const Text('Comenta'),
            ),
          ),
        ),
        s: s,
      ));

      await tester.tap(find.text('Comenta'));
      await tester.pump();
      expect(allowed, isFalse);
      expect(find.text('Inicia sessió per fer-ho'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1)); // the snack bar slides in

      await tester.tap(find.widgetWithText(SnackBarAction, 'Inicia sessió'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(auth.logins, 1);

      await tester.tap(find.text('Comenta'));
      expect(allowed, isTrue);
    });

    testWidgets('in local mode (no session) every action is allowed', (tester) async {
      bool? allowed;
      await tester.pumpWidget(app(Scaffold(
        body: Builder(
          builder: (context) =>
              TextButton(onPressed: () => allowed = ensureSignedIn(context), child: const Text('Vota')),
        ),
      )));
      await tester.tap(find.text('Vota'));
      expect(allowed, isTrue);
    });
  });
}
