import 'civic_action.dart';

/// Autor d'un post. Mateixos camps que `users` al backend.
class UserSummary {
  const UserSummary({
    required this.id,
    required this.username,
    this.displayName,
    this.avatarUrl,
    this.neighborhood,
  });

  final String id;
  final String username;
  final String? displayName;
  final String? avatarUrl;
  final String? neighborhood;

  String get name => (displayName == null || displayName!.isEmpty) ? '@$username' : displayName!;

  String get initials {
    final source = displayName ?? username;
    final parts = source.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => p[0]).join().toUpperCase();
  }
}

/// Perfil amb tot el que fa servir la gamificació i la part social.
class UserProfile {
  const UserProfile({
    required this.summary,
    required this.points,
    required this.streakDays,
    required this.streakFreezes,
    required this.actionsToday,
    this.followers = 0,
    this.following = 0,
    this.reportsCount = 0,
    this.isFollowedByMe = false,
    this.weekStats,
  });

  final UserSummary summary;
  final int points;
  final int streakDays;
  final int streakFreezes;
  final int actionsToday;
  final int followers;
  final int following;
  final int reportsCount;
  final bool isFollowedByMe;
  final ActivityStats? weekStats;

  UserProfile copyWith({
    int? points,
    int? streakDays,
    int? actionsToday,
    int? followers,
    int? reportsCount,
    bool? isFollowedByMe,
    ActivityStats? weekStats,
  }) =>
      UserProfile(
        summary: summary,
        points: points ?? this.points,
        streakDays: streakDays ?? this.streakDays,
        streakFreezes: streakFreezes,
        actionsToday: actionsToday ?? this.actionsToday,
        followers: followers ?? this.followers,
        following: following,
        reportsCount: reportsCount ?? this.reportsCount,
        isFollowedByMe: isFollowedByMe ?? this.isFollowedByMe,
        weekStats: weekStats ?? this.weekStats,
      );
}
