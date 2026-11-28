import '../models/civic_action.dart';
import '../models/monthly_wrap.dart';
import '../models/post.dart';
import '../models/user_profile.dart';

enum FeedFilter { all, reports, achievements }

/// Contracte entre el feed i el backend.
/// Ara mateix hi ha [MockFeedRepository]; el backend ha d'implementar
/// aquesta interfície (API REST, Firebase, Supabase...).
abstract class FeedRepository {
  Future<UserProfile> currentUser();

  /// Feed del barri. Retorna una pàgina limitada (no hi ha scroll infinit).
  Future<List<Post>> fetchFeed({FeedFilter filter = FeedFilter.all});

  Future<void> setKudos(String postId, {required bool value});

  Future<void> confirmReport(String postId);

  /// Desa els punts guanyats. Idealment el backend els recalcula
  /// per evitar trampes; el client només fa de feedback immediat.
  Future<void> registerAction(CivicActionType action, int points);

  Future<Post> publishStats(ActivityStats stats, {String? text});

  Future<Post> publishWrap(MonthlyWrap wrap);

  Future<ActivityStats> weeklyStats();

  /// Resum del mes. L'arquetip el genera la IA.
  Future<MonthlyWrap> monthlyWrap();

  Future<List<BarriScore>> barriRanking();

  Future<DailyChallenge> dailyChallenge();
}
