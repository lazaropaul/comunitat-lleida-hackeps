import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'session_controller.dart';

/// Abans d'una acció que necessita compte (reportar, votar, comentar,
/// seguir…): retorna true si es pot fer. Si no hi ha sessió, avisa amb un
/// botó "Inicia sessió" en lloc de fallar en silenci.
///
/// En mode local (sense backend) sempre es pot.
bool ensureSignedIn(BuildContext context, {String? message, String? actionLabel}) {
  final session = SessionScope.maybeOf(context, listen: false);
  if (session == null || session.isSignedIn) return true;
  showLoginPrompt(context, session, message: message, actionLabel: actionLabel);
  return false;
}

void showLoginPrompt(BuildContext context, SessionController session,
    {String? message, String? actionLabel}) {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(session.canSignIn ? message ?? l.loginRequired : l.loginUnavailable),
      action: session.canSignIn
          ? SnackBarAction(label: actionLabel ?? l.signIn, onPressed: session.signIn)
          : null,
    ));
}
