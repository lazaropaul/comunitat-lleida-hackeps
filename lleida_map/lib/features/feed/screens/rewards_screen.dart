import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../l10n/errors.dart';
import '../../../l10n/l10n.dart';
import '../feed_style.dart';
import '../models/reward.dart';
import '../state/feed_controller.dart';

/// Premis dels comerços de Lleida que es paguen amb punts.
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key, required this.controller});

  final FeedController controller;

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  FeedController get c => widget.controller;
  List<Reward>? _rewards;
  List<Voucher> _vouchers = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rewards = await c.availableRewards();
      final vouchers = await c.myVouchers();
      if (!mounted) return;
      setState(() {
        _rewards = rewards;
        _vouchers = vouchers;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _rewards ??= const []);
      _say(errorText(e, context.l10n));
    }
  }

  void _say(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _redeem(Reward r) async {
    final l = context.l10n;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.rewardConfirmTitle(r.cost),
                  style: Theme.of(sheet).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('${r.title} · ${r.shop}'),
              const SizedBox(height: 4),
              Text(l.rewardConfirmBody(c.balance - r.cost), style: Theme.of(sheet).textTheme.bodySmall),
              const SizedBox(height: 18),
              FilledButton(onPressed: () => Navigator.pop(sheet, true), child: Text(l.rewardRedeem)),
              TextButton(onPressed: () => Navigator.pop(sheet, false), child: Text(l.cancel)),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final Voucher voucher;
    try {
      voucher = await c.redeem(r);
    } catch (e) {
      // P. ex. el saldo ha canviat (409 not_enough_points) o el premi ja no hi és.
      if (mounted) _say(errorText(e, context.l10n));
      return;
    }
    await _load();
    if (mounted) showVoucher(context, voucher);
  }

  @override
  Widget build(BuildContext context) => FeedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final rewards = _rewards;

    return Scaffold(
      appBar: AppBar(title: Text(l.rewardsTitle)),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(gradient: FeedStyle.brandGradient, borderRadius: BorderRadius.circular(24)),
              child: Row(
                children: [
                  const Icon(Icons.storefront, color: Colors.white, size: 32),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.rewardsBalance(c.balance),
                            style: theme.textTheme.headlineSmall?.copyWith(color: Colors.white)),
                        Text(l.rewardsSubtitle, style: const TextStyle(color: Colors.white70)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_vouchers.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(l.rewardsMine, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final v in _vouchers)
                Card(
                  elevation: 0,
                  child: ListTile(
                    leading: Icon(v.valid ? Icons.qr_code_2 : Icons.check_circle_outline),
                    title: Text(v.reward.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([
                      v.reward.shop,
                      v.code,
                      if (v.used) l.voucherUsed,
                      if (v.expired) l.voucherExpired,
                    ].join(' · ')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showVoucher(context, v),
                  ),
                ),
            ],
            const SizedBox(height: 20),
            Text(l.rewardsAvailable, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (rewards == null)
              const Center(child: CircularProgressIndicator())
            else
              for (final r in rewards) _RewardTile(reward: r, balance: c.balance, onRedeem: () => _redeem(r)),
          ],
        ),
      ),
    );
  }
}

class _RewardTile extends StatelessWidget {
  const _RewardTile({required this.reward, required this.balance, required this.onRedeem});

  final Reward reward;
  final int balance;
  final VoidCallback onRedeem;

  IconData get _icon => switch (reward.kind) {
        RewardKind.food => Icons.local_cafe_outlined,
        RewardKind.culture => Icons.theater_comedy_outlined,
        RewardKind.sport => Icons.pool_outlined,
        RewardKind.shop => Icons.shopping_basket_outlined,
        RewardKind.transport => Icons.directions_bus_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final missing = reward.cost - balance;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: FeedStyle.card(radius: 20),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: scheme.primaryContainer,
            child: Icon(_icon, color: scheme.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(reward.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                Text('${reward.shop} · ${reward.neighborhood}', style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                Text(
                  missing > 0 ? l.rewardMissing(missing) : l.rewardCost(reward.cost),
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: missing > 0 ? scheme.onSurfaceVariant : scheme.primary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: missing > 0 ? null : onRedeem,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
            child: Text(l.rewardCost(reward.cost)),
          ),
        ],
      ),
    );
  }
}

/// Val amb QR per ensenyar a la botiga.
Future<void> showVoucher(BuildContext context, Voucher v) {
  final l = context.l10n;
  final date = DateFormat.yMMMd(l.localeName).format(v.expiresAt);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) {
      final theme = Theme.of(sheet);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(v.reward.shop, style: theme.textTheme.labelLarge),
              Text(v.reward.title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: FeedStyle.card(radius: 20),
                // Un val gastat o caducat ja no es pot ensenyar a la botiga.
                child: v.valid
                    ? QrImageView(data: v.qrData, size: 200, backgroundColor: Colors.white)
                    : SizedBox.square(
                        dimension: 200,
                        child: Icon(Icons.check_circle_outline, size: 96, color: theme.colorScheme.outline)),
              ),
              const SizedBox(height: 12),
              SelectableText(v.code,
                  style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 2, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (v.valid) ...[
                Text(l.voucherHint, textAlign: TextAlign.center),
                Text(l.voucherExpires(date), style: theme.textTheme.bodySmall),
              ] else
                Text(v.used ? l.voucherUsed : l.voucherExpired, style: theme.textTheme.titleSmall),
            ],
          ),
        ),
      );
    },
  );
}
