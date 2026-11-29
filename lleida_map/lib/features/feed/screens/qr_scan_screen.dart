import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/config.dart';
import '../../../l10n/l10n.dart';
import '../feed_style.dart';
import '../gamification/points_engine.dart';
import '../models/civic_action.dart';
import '../models/qr_place.dart';
import '../state/feed_controller.dart';
import '../widgets/action_feedback.dart';

/// Obre l'escàner per verificar una acció (bus o comerç) i en suma els punts.
/// Amb QR vàlid els punts base es doblen; sense QR es registra igualment
/// (menys el comerç amb backend, que el demana sempre).
///
/// El codi s'envia tal qual: amb backend, el servidor en comprova la signatura
/// i en dona el nom del lloc.
Future<void> verifyWithQr(BuildContext context, FeedController controller, CivicActionType action) async {
  final raw = await Navigator.of(context).push<String>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => QrScanScreen(action: action),
  ));
  if (raw == null || !context.mounted) return;
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);

  if (raw.isEmpty) {
    await registerWithFeedback(context, controller, action);
    return;
  }
  final place = QrPlace.parse(raw);
  if (place == null || place.action != action) {
    messenger.showSnackBar(SnackBar(content: Text(l.qrWrongCode)));
    return;
  }
  final outcome = await registerWithFeedback(context, controller, action, qrCode: raw.trim());
  if (outcome != null && outcome.verified) {
    messenger.showSnackBar(SnackBar(content: Text(l.qrVerifiedAt((outcome.place ?? place).name))));
  }
}

class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key, required this.action});

  final CivicActionType action;

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final _scanner = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _done = false;

  bool get _isBus => widget.action == CivicActionType.publicTransport;

  void _finish(String value) {
    if (_done) return;
    _done = true;
    Navigator.of(context).pop(value);
  }

  void _onDetect(BarcodeCapture capture) {
    for (final b in capture.barcodes) {
      final value = b.rawValue;
      if (value != null && value.isNotEmpty) {
        _finish(value);
        return;
      }
    }
  }

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final base = PointsEngine.basePoints[widget.action] ?? 0;

    return FeedTheme(
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(_isBus ? l.qrTitleBus : l.qrTitleShop),
        ),
        body: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _scanner,
                    onDetect: _onDetect,
                    errorBuilder: (context, error) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 40),
                            const SizedBox(height: 12),
                            Text(AppConfig.useApi ? l.qrNoCameraNoDemo : l.qrNoCamera,
                                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Marc on posar el codi.
                  Center(
                    child: Container(
                      width: 240,
                      height: 240,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(_isBus ? l.qrHintBus : l.qrHintShop,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(l.qrDoublePoints(base * 2, base), style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 16),
                    // A la demo sense backend no hi ha QR enganxats a les parades: es
                    // pot simular. Amb backend no: el mòbil no pot signar codis.
                    if (!AppConfig.useApi)
                      FilledButton.tonalIcon(
                        onPressed: () => _finish(_isBus ? QrPlace.demoBus : QrPlace.demoShop),
                        icon: const Icon(Icons.qr_code_2),
                        label: Text(l.qrSimulate),
                      ),
                    const SizedBox(height: 4),
                    // El servidor no dona punts de comerç sense el QR.
                    if (_isBus || !AppConfig.useApi)
                      TextButton(onPressed: () => _finish(''), child: Text(l.qrSkip(base))),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
