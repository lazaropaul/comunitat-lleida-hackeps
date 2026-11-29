import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../data/api/api_client.dart';
import '../../../l10n/l10n.dart';
import '../../../screens/camera_capture_screen.dart';
import '../feed_style.dart';
import '../l10n_labels.dart';
import '../models/official_update.dart';
import '../models/post.dart';
import '../state/feed_controller.dart';
import '../widgets/ticket_tracker.dart';
import 'admin_flows.dart';

/// Panell de l'Ajuntament: totes les incidències per fase i resposta oficial.
/// Ara s'hi entra amb el "Mode Ajuntament" del perfil; amb el backend,
/// només els comptes amb rol d'Ajuntament a Auth0.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.controller});

  final FeedController controller;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<Post>? _reports;
  TicketStage _filter = TicketStage.received;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final reports = await widget.controller.allReports();
    if (mounted) setState(() => _reports = reports);
  }

  TicketStage _stageOf(Post p) => p.stage ?? TicketStage.received;

  Future<void> _respond(Post post) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => FeedTheme(child: _RespondSheet(controller: widget.controller, post: post)),
    );
    if (sent == true) await _load();
  }

  @override
  Widget build(BuildContext context) => FeedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final l = context.l10n;
    final reports = _reports;
    final counts = {for (final s in TicketStage.values) s: reports?.where((p) => _stageOf(p) == s).length ?? 0};
    final shown = reports?.where((p) => _stageOf(p) == _filter).toList() ?? [];

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.adminTitle),
          bottom: TabBar(tabs: [Tab(text: l.adminTabReports), Tab(text: l.adminTabBarris)]),
        ),
        body: TabBarView(
          children: [
            _reportsTab(context, reports, counts, shown),
            AdminFlowsView(controller: widget.controller),
          ],
        ),
      ),
    );
  }

  Widget _reportsTab(BuildContext context, List<Post>? reports, Map<TicketStage, int> counts, List<Post> shown) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return reports == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  Row(
                    children: [
                      for (final s in TicketStage.values)
                        Expanded(
                          child: Container(
                            margin: EdgeInsets.only(right: s == TicketStage.resolved ? 0 : 8),
                            padding: const EdgeInsets.all(12),
                            decoration: FeedStyle.card(radius: 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${counts[s]}',
                                    style: theme.textTheme.headlineSmall?.copyWith(color: s.color)),
                                Text(s.label(l), style: theme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<TicketStage>(
                    segments: [
                      for (final s in TicketStage.values) ButtonSegment(value: s, label: Text(s.label(l))),
                    ],
                    selected: {_filter},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _filter = v.first),
                  ),
                  const SizedBox(height: 12),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(child: Text(l.adminEmpty)),
                    ),
                  for (final p in shown)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: FeedStyle.card(radius: 20),
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                        title: Text(p.incident!.type.localized(l),
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          [
                            if (p.text != null) p.text!,
                            '@${p.author.username} · ${timeAgo(l, p.createdAt)} · ${l.adminSupports(p.confirmations)}',
                          ].join('\n'),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: FilledButton.tonal(onPressed: () => _respond(p), child: Text(l.adminRespond)),
                        onTap: () => _respond(p),
                      ),
                    ),
                ],
              ),
            );
  }
}

class _RespondSheet extends StatefulWidget {
  const _RespondSheet({required this.controller, required this.post});

  final FeedController controller;
  final Post post;

  @override
  State<_RespondSheet> createState() => _RespondSheetState();
}

class _RespondSheetState extends State<_RespondSheet> {
  late TicketStage _stage = _next(widget.post.stage ?? TicketStage.received);
  final _text = TextEditingController();
  bool _sending = false;

  /// Foto de prova: obligatòria per donar-la per resolta.
  Uint8List? _photo;

  bool get _needsPhoto => _stage == TicketStage.resolved;
  bool get _canSend => !_sending && _text.text.trim().isNotEmpty && (!_needsPhoto || _photo != null);

  Future<void> _takePhoto(ImageSource source) async {
    Uint8List? bytes;
    // Al web, image_picker només obre un selector d'arxius: fem servir la webcam.
    if (kIsWeb && source == ImageSource.camera) {
      bytes = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => const CameraCaptureScreen()),
      );
    } else {
      try {
        final file = await ImagePicker()
            .pickImage(source: source, maxWidth: 1280, maxHeight: 1280, imageQuality: 75);
        bytes = await file?.readAsBytes();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.adminPhotoError)));
        }
      }
    }
    if (bytes != null && mounted) setState(() => _photo = bytes);
  }

  static TicketStage _next(TicketStage s) => s == TicketStage.received ? TicketStage.inProgress : TicketStage.resolved;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _text.text.trim();
    if (!_canSend) return;
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final failed = l10n.actionFailed;
    try {
      await widget.controller
          .respondAsCityHall(widget.post, _stage, message, photo: _needsPhoto ? _photo : null);
    } catch (e) {
      // P. ex. 403 si el compte no té el permís de l'Ajuntament.
      if (mounted) setState(() => _sending = false);
      messenger.showSnackBar(SnackBar(content: Text(e is ApiException ? e.localized(l10n) : failed)));
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final templates = switch (_stage) {
      TicketStage.received => [l.adminTemplateReceived],
      TicketStage.inProgress => [l.adminTemplateProgress1, l.adminTemplateProgress2],
      TicketStage.resolved => [l.adminTemplateResolved1, l.adminTemplateResolved2],
    };

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.adminRespondTitle, style: theme.textTheme.titleLarge),
          Text(widget.post.incident!.type.localized(l), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 14),
          SegmentedButton<TicketStage>(
            segments: [for (final s in TicketStage.values) ButtonSegment(value: s, label: Text(s.label(l)))],
            selected: {_stage},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _stage = v.first),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final t in templates)
                ActionChip(
                  label: Text(t, overflow: TextOverflow.ellipsis),
                  onPressed: () => setState(() => _text.text = t),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _text,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              hintText: l.adminMessageHint,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_needsPhoto) ...[
            const SizedBox(height: 14),
            Text(l.adminProofTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            Text(l.adminProofHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            if (_photo case final bytes?)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.memory(bytes, height: 170, width: double.infinity, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: IconButton.filledTonal(
                      tooltip: l.adminProofRemove,
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _photo = null),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _takePhoto(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(l.adminProofCamera),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _takePhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(l.adminProofGallery),
                    ),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: FeedStyle.official),
            onPressed: _canSend ? _send : null,
            icon: const Icon(Icons.verified_outlined),
            label: Text(l.adminPublish),
          ),
        ],
      ),
    );
  }
}
