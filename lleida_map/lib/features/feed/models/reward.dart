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
  const Voucher({required this.code, required this.reward, required this.createdAt});

  final String code;
  final Reward reward;
  final DateTime createdAt;

  /// Text que porta el QR.
  String get qrData => 'lleida:val:$code';

  static const validity = Duration(days: 30);
  DateTime get expiresAt => createdAt.add(validity);
}
