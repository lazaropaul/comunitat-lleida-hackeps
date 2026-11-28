import '../../../models/incident.dart';
import 'civic_action.dart';
import 'monthly_wrap.dart';
import 'official_update.dart';
import 'perspective.dart';
import 'user_profile.dart';

enum PostKind {
  /// Incidència del mapa (model Incident).
  report,

  /// Estadístiques compartides estil Strava.
  statsShare,

  /// Resum mensual compartit.
  wrapShare,

  /// Fita aconseguida (pujar de nivell, incidència resolta...).
  achievement,
}

class Post {
  const Post({
    required this.id,
    required this.author,
    required this.kind,
    required this.createdAt,
    this.text,
    this.incident,
    this.perspectives = const [],
    this.stats,
    this.wrap,
    this.likeCount = 0,
    this.likedByMe = false,
    this.commentCount = 0,
    this.updates = const [],
  });

  final String id;
  final UserSummary author;
  final PostKind kind;
  final DateTime createdAt;
  final String? text;

  /// La incidència tal com la guarda el mapa.
  final Incident? incident;

  /// Com afecta a cada perfil (ho genera la IA).
  final List<PerspectiveImpact> perspectives;

  final ActivityStats? stats;
  final MonthlyWrap? wrap;

  final int likeCount;
  final bool likedByMe;
  final int commentCount;

  /// Respostes de l'Ajuntament, de la més antiga a la més nova.
  final List<OfficialUpdate> updates;

  OfficialUpdate? get latestUpdate => updates.isEmpty ? null : updates.last;

  /// Fase actual del tiquet (null si no és una incidència o encara no hi ha resposta).
  TicketStage? get stage => latestUpdate?.stage;

  /// La resposta oficial es mostra fixada uns dies.
  bool get pinned => latestUpdate?.pinned ?? false;

  int get confirmations => incident?.supportCount ?? 0;
  bool confirmedBy(String userId) => incident?.supporters.contains(userId) ?? false;

  Post copyWith({
    Incident? incident,
    int? likeCount,
    bool? likedByMe,
    int? commentCount,
    List<OfficialUpdate>? updates,
  }) =>
      Post(
        id: id,
        author: author,
        kind: kind,
        createdAt: createdAt,
        text: text,
        incident: incident ?? this.incident,
        perspectives: perspectives,
        stats: stats,
        wrap: wrap,
        likeCount: likeCount ?? this.likeCount,
        likedByMe: likedByMe ?? this.likedByMe,
        commentCount: commentCount ?? this.commentCount,
        updates: updates ?? this.updates,
      );
}

class Comment {
  const Comment({
    required this.id,
    required this.author,
    required this.body,
    required this.createdAt,
    this.editedAt,
    this.official = false,
  });

  final String id;
  final UserSummary author;
  final String body;
  final DateTime createdAt;

  /// Data de l'última edició (null si no s'ha editat mai).
  final DateTime? editedAt;

  /// Comentari de l'Ajuntament: es fixa a dalt i es pinta diferent uns dies.
  final bool official;

  bool get edited => editedAt != null;
  bool get pinned => official && DateTime.now().difference(createdAt) < OfficialUpdate.pinDuration;

  Comment edit(String newBody) => Comment(
        id: id,
        author: author,
        body: newBody,
        createdAt: createdAt,
        editedAt: DateTime.now(),
        official: official,
      );
}

/// Pàgina del feed amb paginació per cursor (com el backend).
class FeedPage {
  const FeedPage({required this.posts, this.nextCursor});

  final List<Post> posts;
  final String? nextCursor;

  bool get hasMore => nextCursor != null;
}
