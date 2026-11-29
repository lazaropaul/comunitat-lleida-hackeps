import 'package:flutter/material.dart';

import '../../../l10n/errors.dart';
import '../../../l10n/l10n.dart';
import '../models/action_outcome.dart';
import '../models/civic_action.dart';
import '../state/feed_controller.dart';

/// Registra una acció des d'un botó. Els punts surten al toast de recompensa;
/// si no s'ha pogut (p. ex. el límit del dia), ho diu amb un SnackBar.
Future<ActionOutcome?> registerWithFeedback(
  BuildContext context,
  FeedController controller,
  CivicActionType action, {
  String? qrCode,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l = context.l10n;
  final outcome = await controller.registerAction(action, qrCode: qrCode);
  final error = controller.actionFailure;
  if (outcome == null && error != null) messenger?.showSnackBar(SnackBar(content: Text(errorText(error, l))));
  return outcome;
}
