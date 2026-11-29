import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../l10n_labels.dart';
import '../models/perspective.dart';

/// "Com afecta a cadascú": una mateixa situació no afecta igual tots els perfils.
///
/// Mostra [impacts] i, la primera vegada que s'obre, demana les del backend
/// (les escriu la IA) amb [load]. Mentre es carreguen es veu un indicador; si
/// la petició falla, es queden les que hi havia (i es torna a provar en
/// tornar-lo a obrir).
///
/// Amb el backend, [impacts] és buit: no se n'inventa cap. Llavors la
/// capçalera tancada diu "Toca per veure-ho" fins que arriben les de debò.
class PerspectivesPanel extends StatefulWidget {
  const PerspectivesPanel({super.key, required this.impacts, this.load});

  final List<PerspectiveImpact> impacts;
  final Future<Perspectives> Function()? load;

  @override
  State<PerspectivesPanel> createState() => _PerspectivesPanelState();
}

class _PerspectivesPanelState extends State<PerspectivesPanel> {
  List<PerspectiveImpact>? _loaded;
  bool _aiGenerated = false;
  bool _loading = false;

  /// L'última petició ha fallat (o no n'ha tornat cap) i no hi ha res a mostrar.
  bool _failed = false;

  Future<void> _onExpansionChanged(bool open) async {
    final load = widget.load;
    if (!open || load == null || _loading || _loaded != null) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final result = await load();
      if (!mounted) return;
      setState(() {
        if (result.items.isNotEmpty) {
          _loaded = result.items;
          _aiGenerated = result.aiGenerated;
        }
        _failed = result.items.isEmpty && widget.impacts.isEmpty;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = widget.impacts.isEmpty;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final impacts = _loaded ?? widget.impacts;
    // Res a mostrar ni res a demanar.
    if (impacts.isEmpty && widget.load == null) return const SizedBox.shrink();
    final l = context.l10n;
    final theme = Theme.of(context);
    final neg = impacts.where((i) => i.score < 0).length;
    final pos = impacts.where((i) => i.score > 0).length;
    final summary = impacts.isEmpty
        ? l.perspectivesTapToSee
        : (pos == 0 ? l.perspectivesHarms(neg, impacts.length) : l.perspectivesMixed(neg, pos));

    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const RoundedRectangleBorder(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          onExpansionChanged: _onExpansionChanged,
          leading: impacts.isEmpty
              ? SizedBox(
                  width: 40,
                  child: Icon(Icons.groups_outlined, color: theme.colorScheme.onSurfaceVariant),
                )
              : _MiniFaces(impacts: impacts),
          title: Text(l.perspectivesTitle,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          subtitle: Text(summary, style: theme.textTheme.bodySmall),
          children: _loading
              ? const [
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                  ),
                ]
              : [
                  for (final i in impacts) _ImpactRow(impact: i),
                  if (_aiGenerated) const _AiHint(),
                  if (impacts.isEmpty && _failed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(l.perspectivesUnavailable, style: theme.textTheme.bodySmall),
                    ),
                ],
        ),
      ),
    );
  }
}

/// "Generat amb IA", només quan les ha escrit la IA del backend.
class _AiHint extends StatelessWidget {
  const _AiHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, size: 14, color: color),
          const SizedBox(width: 4),
          Text(context.l10n.perspectivesAiHint, style: theme.textTheme.labelSmall?.copyWith(color: color)),
        ],
      ),
    );
  }
}

/// Puntets de color, un per perfil, per veure l'equilibri d'un cop d'ull.
class _MiniFaces extends StatelessWidget {
  const _MiniFaces({required this.impacts});

  final List<PerspectiveImpact> impacts;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final i in impacts)
            Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(color: scoreColor(context, i.score), shape: BoxShape.circle),
            ),
        ],
      ),
    );
  }
}

Color scoreColor(BuildContext context, int score) => switch (score) {
      <= -2 => const Color(0xFFD32F2F),
      -1 => const Color(0xFFFF8A65),
      0 => Theme.of(context).colorScheme.outlineVariant,
      1 => const Color(0xFF81C784),
      _ => const Color(0xFF2E7D32),
    };

class _ImpactRow extends StatelessWidget {
  const _ImpactRow({required this.impact});

  final PerspectiveImpact impact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: scoreColor(context, impact.score).withAlpha(40),
            child: Icon(impact.profile.icon, size: 18, color: scoreColor(context, impact.score)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(impact.profile.label(context.l10n), style: theme.textTheme.labelLarge),
                Text(impact.comment, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _ScoreBar(score: impact.score),
        ],
      ),
    );
  }
}

/// Barra -2..+2: a l'esquerra negatiu, a la dreta positiu.
class _ScoreBar extends StatelessWidget {
  const _ScoreBar({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final color = scoreColor(context, score);
    final empty = Theme.of(context).colorScheme.surfaceContainerHighest;
    bool filled(int i) => score < 0 ? (i < 0 && i >= score) : (i > 0 && i <= score);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        width: 60,
        child: Row(
          children: [
            for (var i = -2; i <= 2; i++)
              if (i == 0)
                Container(width: 2, height: 12, color: Theme.of(context).colorScheme.outline)
              else
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      color: filled(i) ? color : empty,
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
