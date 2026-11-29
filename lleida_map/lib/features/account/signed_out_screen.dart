import 'package:flutter/material.dart';

import '../../core/auth/session_controller.dart';
import '../../core/locale_controller.dart';
import '../../l10n/l10n.dart';
import '../feed/feed_style.dart';
import '../feed/screens/profile_screen.dart';

/// La pestanya Perfil sense sessió (amb backend): què es guanya entrant i el
/// botó "Inicia sessió".
class SignedOutScreen extends StatelessWidget {
  const SignedOutScreen({super.key, required this.session, this.locale});

  final SessionController session;
  final LocaleController? locale;

  @override
  Widget build(BuildContext context) => FeedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(actions: [if (locale != null) LanguageMenu(locale: locale!)]),
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                const Icon(Icons.people_alt_outlined, size: 72, color: FeedStyle.brand),
                const SizedBox(height: 16),
                Text(l.signedOutTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(l.signedOutBody, textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 24),
                if (session.canSignIn)
                  FilledButton.icon(
                    key: const Key('sign-in'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: session.busy ? null : session.signIn,
                    icon: const Icon(Icons.login),
                    label: Text(l.signIn),
                  )
                else
                  Text(l.loginUnavailable, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                if (session.signInFailed) ...[
                  const SizedBox(height: 12),
                  Text(l.signInFailed,
                      textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
