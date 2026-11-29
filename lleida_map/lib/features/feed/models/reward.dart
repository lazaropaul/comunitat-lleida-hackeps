/// Premi d'un comerç de Lleida que es paga amb punts.
class Reward {
  const Reward({
    required this.id,
    required this.shop,
    required this.title,
    required this.cost,
    required this.neighborhood,
    this.kind = RewardKind.food,
  });

  final String id;
  final String shop;
  final String title;
  final int cost;
  final String neighborhood;
  final RewardKind kind;
}

enum RewardKind { food, culture, sport, shop, transport }

/// Val bescanviat. El comerç escaneja el QR (o llegeix el codi) per validar-lo.
class Voucher {
  /// Sense [expiresAt] (sense backend), caduca als [validity] dies.
  Voucher({required this.code, required this.reward, required this.createdAt, DateTime? expiresAt, this.usedAt})
      : expiresAt = expiresAt ?? createdAt.add(validity);

  final String code;
  final Reward reward;
  final DateTime createdAt;
  final DateTime expiresAt;

  /// Quan el comerç el va validar (null si encara no).
  final DateTime? usedAt;

  bool get used => usedAt != null;
  bool get expired => !used && DateTime.now().isAfter(expiresAt);

  /// Es pot fer servir a la botiga.
  bool get valid => !used && !expired;

  /// Text que porta el QR.
  String get qrData => 'lleida:val:$code';

  static const validity = Duration(days: 30);
}
