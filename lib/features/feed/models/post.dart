import 'civic_action.dart';
import 'monthly_wrap.dart';
import 'perspective.dart';
import 'user_profile.dart';

enum PostKind {
  /// Incidència a la via pública (creada des del mapa).
  report,

  /// Estadístiques compartides estil Strava.
  statsShare,

  /// Resum mensual compartit.
  wrapShare,

  /// Fita aconseguida (pujar de nivell, incidència resolta...).
  achievement,
}

/// Ubicació d'una incidència. Coincideix amb el que pinta el mapa.
class PostLocation {
  const PostLocation({required this.lat, required this.lng, required this.placeName});

  final double lat;
  final double lng;
  final String placeName;

  factory PostLocation.fromJson(Map<String, dynamic> json) => PostLocation(
        lat: (json['lat'] as num).toDouble(),
        lng: (json['lng'] as num).toDouble(),
        placeName: json['placeName'] as String,
      );

  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng, 'placeName': placeName};
}

class Post {
  const Post({
    required this.id,
    required this.author,
    required this.kind,
    required this.createdAt,
    this.text,
    this.imageUrl,
    this.category,
    this.status,
    this.location,
    this.perspectives = const [],
    this.confirmations = 0,
    this.confirmedByMe = false,
    this.stats,
    this.wrap,
    this.kudos = 0,
    this.kudosByMe = false,
    this.comments = 0,
  });

  final String id;
  final UserSummary author;
  final PostKind kind;
  final DateTime createdAt;
  final String? text;
  final String? imageUrl;

  // Incidència
  final ReportCategory? category;
  final ReportStatus? status;
  final PostLocation? location;
  final List<PerspectiveImpact> perspectives;
  final int confirmations;
  final bool confirmedByMe;

  // Estadístiques / wrap
  final ActivityStats? stats;
  final MonthlyWrap? wrap;

  // Interacció social
  final int kudos;
  final bool kudosByMe;
  final int comments;

  Post copyWith({
    ReportStatus? status,
    List<PerspectiveImpact>? perspectives,
    int? confirmations,
    bool? confirmedByMe,
    int? kudos,
    bool? kudosByMe,
    int? comments,
  }) =>
      Post(
        id: id,
        author: author,
        kind: kind,
        createdAt: createdAt,
        text: text,
        imageUrl: imageUrl,
        category: category,
        status: status ?? this.status,
        location: location,
        perspectives: perspectives ?? this.perspectives,
        confirmations: confirmations ?? this.confirmations,
        confirmedByMe: confirmedByMe ?? this.confirmedByMe,
        stats: stats,
        wrap: wrap,
        kudos: kudos ?? this.kudos,
        kudosByMe: kudosByMe ?? this.kudosByMe,
        comments: comments ?? this.comments,
      );

  factory Post.fromJson(Map<String, dynamic> json) => Post(
        id: json['id'] as String,
        author: UserSummary.fromJson(json['author'] as Map<String, dynamic>),
        kind: PostKind.values.byName(json['kind'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
        text: json['text'] as String?,
        imageUrl: json['imageUrl'] as String?,
        category: json['category'] == null
            ? null
            : ReportCategory.values.byName(json['category'] as String),
        status: json['status'] == null
            ? null
            : ReportStatus.values.byName(json['status'] as String),
        location: json['location'] == null
            ? null
            : PostLocation.fromJson(json['location'] as Map<String, dynamic>),
        perspectives: (json['perspectives'] as List<dynamic>? ?? [])
            .map((e) => PerspectiveImpact.fromJson(e as Map<String, dynamic>))
            .toList(),
        confirmations: (json['confirmations'] as num?)?.toInt() ?? 0,
        confirmedByMe: json['confirmedByMe'] as bool? ?? false,
        stats: json['stats'] == null
            ? null
            : ActivityStats.fromJson(json['stats'] as Map<String, dynamic>),
        wrap: json['wrap'] == null
            ? null
            : MonthlyWrap.fromJson(json['wrap'] as Map<String, dynamic>),
        kudos: (json['kudos'] as num?)?.toInt() ?? 0,
        kudosByMe: json['kudosByMe'] as bool? ?? false,
        comments: (json['comments'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'author': author.toJson(),
        'kind': kind.name,
        'createdAt': createdAt.toIso8601String(),
        'text': text,
        'imageUrl': imageUrl,
        'category': category?.name,
        'status': status?.name,
        'location': location?.toJson(),
        'perspectives': perspectives.map((p) => p.toJson()).toList(),
        'confirmations': confirmations,
        'confirmedByMe': confirmedByMe,
        'stats': stats?.toJson(),
        'wrap': wrap?.toJson(),
        'kudos': kudos,
        'kudosByMe': kudosByMe,
        'comments': comments,
      };
}
