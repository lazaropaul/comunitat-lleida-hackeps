import 'package:flutter/material.dart';

import '../../core/auth/session_controller.dart';
import '../../data/api/api_client.dart';
import '../../data/neighborhoods.dart';
import '../../l10n/l10n.dart';

/// Primer inici de sessió: el backend encara no té perfil (`needs_onboarding`).
/// Es tria el nom d'usuari (amb les regles del backend), el nom visible i el
/// barri, i es desa amb `PUT /me`.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.session});

  final SessionController session;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  String? _neighborhood;
  bool _saving = false;

  /// El nom que el backend ha dit que ja existeix (per marcar-lo al camp).
  String? _taken;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _displayName.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _taken = null;
      _error = null;
    });
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.session.completeOnboarding(
        username: _username.text,
        displayName: _displayName.text,
        neighborhood: _neighborhood,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'username_taken') {
          _taken = SessionController.normalizeUsername(_username.text);
        } else {
          _error = e.localized(context.l10n);
        }
      });
      _form.currentState!.validate();
    } catch (_) {
      if (mounted) setState(() => _error = context.l10n.onboardingFailed);
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: _saving ? null : widget.session.signOut,
            child: Text(l.signOut),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                children: [
                  Text(l.onboardingTitle,
                      style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(l.onboardingSubtitle, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 24),
                  TextFormField(
                    key: const Key('onboarding-username'),
                    controller: _username,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l.onboardingUsername,
                      helperText: l.onboardingUsernameHelp,
                      prefixText: '@',
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final v = value ?? '';
                      if (!SessionController.isValidUsername(v)) return l.onboardingUsernameInvalid;
                      if (_taken != null && SessionController.normalizeUsername(v) == _taken) {
                        return l.onboardingUsernameTaken;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('onboarding-display-name'),
                    controller: _displayName,
                    maxLength: 80,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: l.onboardingDisplayName,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    key: const Key('onboarding-neighborhood'),
                    initialValue: _neighborhood,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l.onboardingNeighborhood,
                      helperText: l.onboardingNeighborhoodHelp,
                      helperMaxLines: 2,
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      DropdownMenuItem(value: null, child: Text(l.onboardingNeighborhoodNone)),
                      for (final n in lleidaNeighborhoods) DropdownMenuItem(value: n, child: Text(n)),
                    ],
                    onChanged: (value) => setState(() => _neighborhood = value),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const Key('onboarding-save'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : Text(l.onboardingStart),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
