import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/config.dart';
import '../../../l10n/l10n.dart';
import '../../../location/location_service.dart';
import '../feed_style.dart';
import '../gamification/points_engine.dart';
import '../models/civic_action.dart';
import '../models/qr_place.dart';
import '../state/feed_controller.dart';
import '../state/qr_verifier.dart';
import '../widgets/action_feedback.dart';

/// Què ha tornat l'escàner: el text del QR i si era una simulació de la demo.
class QrScan {
  const QrScan(this.raw, {this.simulated = false});

  final String raw;
  final bool simulated;
}

/// Obre l'escàner per verificar una acció (bus o comerç) i en suma els punts.
/// Amb QR vàlid i al lloc, els punts base es doblen; sense QR es registra
/// igualment (menys el comerç amb backend, que el demana sempre).
Future<void> verifyWithQr(BuildContext context, FeedController controller, CivicActionType action) =>
    _scanAndReward(context, controller, action);

/// Lector QR genèric: reconeix sol si és una parada, un comerç o un val.
Future<void> openQrReader(BuildContext context, FeedController controller) =>
    _scanAndReward(context, controller, null);

/// Primer es comprova al mòbil (ubicació i que no s'hagi fet servir fa poc) i
/// després el codi s'envia tal qual: amb backend, el servidor en comprova la
/// signatura i en dona el nom del lloc.
Future<void> _scanAndReward(BuildContext context, FeedController controller, CivicActionType? action) async {
  final scan = await Navigator.of(context).push<QrScan>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => QrScanScreen(action: action),
  ));
  if (scan == null || !context.mounted) return;
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  void say(String text) => messenger.showSnackBar(SnackBar(content: Text(text)));

  if (scan.raw.isEmpty) {
    if (action != null) await registerWithFeedback(context, controller, action);
    return;
  }

  // A la demo, "simula" vol dir escanejar el QR estant al lloc.
  final simulatedAt = scan.simulated ? QrPlace.parse(scan.raw)?.location : null;
  say(l.qrLocating);
  final v = await QrVerifier(locate: _currentPosition)
      .check(scan.raw, expected: action, simulatedAt: simulatedAt);
  messenger.hideCurrentSnackBar();
  if (!context.mounted) return;

  switch (v.result) {
    case QrCheck.ok:
      final place = v.place!;
      final outcome = await registerWithFeedback(context, controller, place.action, qrCode: scan.raw.trim());
      if (outcome != null && outcome.verified) say(l.qrVerifiedAt((outcome.place ?? place).name));
    case QrCheck.voucher:
      say(l.qrIsVoucher(v.voucherCode!));
    case QrCheck.wrongCode:
      say(l.qrWrongCode);
    case QrCheck.alreadyUsed:
      say(l.qrAlreadyUsed(v.place!.name));
    case QrCheck.noLocation:
      say(l.qrNoLocation);
    case QrCheck.tooFar:
      say(l.qrTooFar(v.distance!.round(), QrVerifier.maxDistance.round()));
  }
}

/// Posició actual, o null si no hi ha GPS o permís.
Future<LatLng?> _currentPosition() async {
  try {
    if (await LocationService().ensurePermission() != LocationStatus.ok) return null;
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)),
    );
    return LatLng(p.latitude, p.longitude);
  } catch (_) {
    return null;
  }
}

class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key, this.action});

  /// Null: lector genèric (bus, comerç o val).
  final CivicActionType? action;

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final _scanner = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _done = false;

  bool get _isBus => widget.action == CivicActionType.publicTransport;

  void _finish(String value, {bool simulated = false}) {
    if (_done) return;
    _done = true;
    Navigator.of(context).pop(QrScan(value, simulated: simulated));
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
    final action = widget.action;
    final base = action == null ? 0 : PointsEngine.basePoints[action] ?? 0;
    final title = switch (action) {
      null => l.qrReaderTitle,
      CivicActionType.publicTransport => l.qrTitleBus,
      _ => l.qrTitleShop,
    };
    final hint = switch (action) {
      null => l.qrReaderHint,
      CivicActionType.publicTransport => l.qrHintBus,
      _ => l.qrHintShop,
    };

    return FeedTheme(
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(title),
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
                    Text(hint,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(action == null ? l.qrReaderPoints : l.qrDoublePoints(base * 2, base),
                        style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined, size: 16, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(l.qrGeoNote(QrVerifier.maxDistance.round()),
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // A la demo sense backend no hi ha QR enganxats a les parades: es
                    // pot simular. Amb backend no: el mòbil no pot signar codis.
                    if (!AppConfig.useApi)
                      FilledButton.tonalIcon(
                        onPressed: () => _finish(_isBus ? QrPlace.demoBus : QrPlace.demoShop, simulated: true),
                        icon: const Icon(Icons.qr_code_2),
                        label: Text(l.qrSimulate),
                      ),
                    const SizedBox(height: 4),
                    // El servidor no dona punts de comerç sense el QR.
                    if (action != null && (_isBus || !AppConfig.useApi))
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
