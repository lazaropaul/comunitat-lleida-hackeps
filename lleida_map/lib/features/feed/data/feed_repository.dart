import '../../../models/incident.dart';
import '../models/civic_action.dart';
import '../models/monthly_wrap.dart';
import '../models/post.dart';
import '../models/user_profile.dart';

enum FeedScope { explore, following, neighborhood }

/// Contracte entre el feed i les dades. Ara: [DemoFeedRepository]
/// (incidències reals del mapa + dades d'exemple). Després: el backend.
abstract class FeedRepository {
  Future<UserProfile> currentUser();

  /// Paginació per cursor, igual que el backend (`/feed`, `/explore`).
  Future<FeedPage> fetchFeed({required FeedScope scope, String? cursor});

  Future<void> setLike(String postId, {required bool value});

  /// Confirma ("jo també ho he vist") una incidència. Retorna la incidència actualitzada.
  Future<Incident> setSupport(Post post, {required bool value});

  Future<List<Comment>> comments(String postId);
  Future<Comment> addComment(String postId, String body);

  /// Només es poden editar i esborrar els comentaris propis.
  Future<Comment> editComment(String postId, String commentId, String body);
  Future<void> deleteComment(String postId, String commentId);

  Future<UserProfile> userProfile(String userId);
  Future<List<Post>> userPosts(String userId);
  Future<void> setFollow(String userId, {required bool value});

  /// Desa els punts guanyats per una acció.
  Future<void> registerAction(CivicActionType action, int points);

  Future<Post> publishStats(ActivityStats stats, {String? text});
  Future<Post> publishWrap(MonthlyWrap wrap);

  Future<ActivityStats> weeklyStats();

  /// Resum del mes. L'arquetip el genera la IA.
  Future<MonthlyWrap> monthlyWrap();

  Future<List<BarriScore>> barriRanking();

  /// Rànquing individual: del barri o, amb [cityWide], de tota Lleida.
  Future<List<NeighbourScore>> neighbourRanking({bool cityWide = false});
  Future<DailyChallenge> dailyChallenge();
}
