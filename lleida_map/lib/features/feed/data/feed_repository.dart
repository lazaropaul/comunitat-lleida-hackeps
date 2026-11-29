import 'dart:typed_data';

import '../../../models/incident.dart';
import '../models/action_outcome.dart';
import '../models/barri_flow.dart';
import '../models/civic_action.dart';
import '../models/monthly_wrap.dart';
import '../models/official_update.dart';
import '../models/perspective.dart';
import '../models/post.dart';
import '../models/reward.dart';
import '../models/user_profile.dart';

enum FeedScope { explore, following, neighborhood }

/// La part social del feed: publicacions, comentaris, perfils, seguir i el
/// panell de l'Ajuntament. Implementacions: DemoFeedRepository (dades
/// d'exemple) i ApiFeedRepository (el backend).
/// Els punts i els premis són a [GamificationRepository].
abstract class FeedRepository {
  Future<UserProfile> currentUser();

  /// Paginació per cursor, igual que el backend (`/feed`, `/explore`).
  Future<FeedPage> fetchFeed({required FeedScope scope, String? cursor});

  Future<void> setLike(String postId, {required bool value});

  /// Confirma ("jo també ho he vist") una incidència. Retorna la incidència actualitzada.
  Future<Incident> setSupport(Post post, {required bool value});

  /// Com afecta la incidència a cada perfil. Al backend les escriu la IA la
  /// primera vegada que algú les demana: l'app les demana quan s'obre el panell.
  Future<Perspectives> perspectives(String postId);

  Future<List<Comment>> comments(String postId);
  Future<Comment> addComment(String postId, String body);

  /// Només es poden editar i esborrar els comentaris propis.
  Future<Comment> editComment(String postId, String commentId, String body);
  Future<void> deleteComment(String postId, String commentId);

  Future<UserProfile> userProfile(String userId);
  Future<List<Post>> userPosts(String userId);
  Future<void> setFollow(String userId, {required bool value});

  /// Veïns que han fet alguna cosa les últimes hores (la fila d'"històries"
  /// del feed), sense l'usuari actual. Al backend: `GET /users/active`.
  Future<List<UserSummary>> activeNeighbours();

  /// Publica les estadístiques o el resum del mes al feed.
  Future<Post> publishStats(ActivityStats stats, {String? text});
  Future<Post> publishWrap(MonthlyWrap wrap);

  // ------------------------------------------------- panell de l'Ajuntament

  /// Resposta oficial a una incidència (canvi de fase + missatge).
  /// Per donar-la per resolta cal una foto de prova ([photo]).
  /// Al backend, només un usuari amb rol d'Ajuntament a Auth0.
  Future<void> addOfficialUpdate(String postId, TicketStage stage, String message, {Uint8List? photo});

  /// Històric agregat de qui reporta on (barri de qui reporta → barri de la incidència).
  Future<List<BarriFlow>> reportFlows();
}

/// Punts, nivells, rànquings, reptes i premis. Implementacions:
/// DemoFeedRepository (calcula els punts al mòbil amb PointsEngine) i
/// ApiGamificationRepository (els calcula el backend).
abstract class GamificationRepository {
  /// Registra una acció i torna els punts que ha donat i els totals de després.
  ///
  /// [qrCode] és el codi escanejat tal qual (parada o comerç): la verifica.
  /// Les accions automàtiques (reportar, confirmar, incidència resolta) les
  /// premia el backend sol quan passen: aquí només se'n llegeix el resultat, i
  /// torna null si no n'ha donat cap (p. ex. ja s'havia confirmat abans).
  /// Si no es pot (límit del dia, QR dolent…) llança una ApiException.
  Future<ActionOutcome?> registerAction(CivicActionType action, {String? qrCode});

  /// Punts guanyats, saldo, ratxa i accions d'avui.
  Future<PointsStatus> pointsStatus();

  Future<ActivityStats> weeklyStats();

  /// Resum del mes. L'arquetip el genera la IA.
  Future<MonthlyWrap> monthlyWrap();

  Future<List<BarriScore>> barriRanking();

  /// Rànquing individual: del barri o, amb [cityWide], de tota Lleida.
  Future<List<NeighbourScore>> neighbourRanking({bool cityWide = false});
  Future<DailyChallenge> dailyChallenge();

  // ------------------------------------------------- premis dels comerços

  /// Punts que es poden gastar: els guanyats menys els bescanviats.
  /// El nivell es calcula amb els guanyats, així gastar no fa baixar de nivell.
  Future<int> balance();
  Future<List<Reward>> rewards();
  Future<List<Voucher>> vouchers();

  /// Gasta punts i torna el val amb el codi per ensenyar a la botiga.
  Future<Voucher> redeem(String rewardId);
}
