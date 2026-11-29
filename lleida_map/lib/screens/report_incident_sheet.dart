import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../features/feed/l10n_labels.dart';
import '../l10n/l10n.dart';
import '../models/incident.dart';
import 'camera_capture_screen.dart';
import 'voice_dictation_button.dart';

/// Lo que el usuario rellena al reportar.
class IncidentDraft {
  const IncidentDraft(this.type, this.description, this.photo);
  final IncidentType type;
  final String description;
  final Uint8List? photo;
}

/// Formulario de incidencia. Devuelve un [IncidentDraft] con Navigator.pop,
/// o null si se cancela.
class ReportIncidentSheet extends StatefulWidget {
  const ReportIncidentSheet({super.key, required this.target, this.placeName, this.transcribe});

  final IncidentTarget target;

  /// Nombre del contenedor o parada; null = en la ubicación del usuario.
  final String? placeName;

  /// Dictat per veu (Gemini, a través del backend). Null = sense micròfon.
  final Transcribe? transcribe;

  @override
  State<ReportIncidentSheet> createState() => _ReportIncidentSheetState();
}

class _ReportIncidentSheetState extends State<ReportIncidentSheet> {
  IncidentType? _type;
  final _description = TextEditingController();
  final _picker = ImagePicker();
  Uint8List? _photo;

  /// Reduce la foto (≈100–200 KB) para que quepa en el dispositivo y
  /// se envíe rápido al backend.
  Future<void> _pickPhoto(ImageSource source) async {
    // En web, image_picker con la cámara solo abre un selector de archivos:
    // usamos nuestra pantalla con la webcam en directo.
    if (kIsWeb && source == ImageSource.camera) {
      final bytes = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => const CameraCaptureScreen()),
      );
      if (bytes != null && mounted) setState(() => _photo = bytes);
      return;
    }
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 70,
      );
      if (file == null) return; // cancelado
      final bytes = await file.readAsBytes();
      if (mounted) setState(() => _photo = bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.reportPhotoError)),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    // Repinta para activar/desactivar "Enviar" cuando el tipo es "Altres".
    _description.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  /// Afegeix el text dictat al final del que ja hi hagués escrit.
  void _appendDictation(String text) {
    final current = _description.text.trimRight();
    final joined = current.isEmpty ? text : '$current $text';
    final value = joined.length > 1000 ? joined.substring(0, 1000) : joined;
    _description.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  bool get _canSend =>
      _type != null && (_type != IncidentType.altres || _description.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.mapReportIncident, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(widget.placeName ?? l.reportAtCurrentLocation),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in IncidentType.forTarget(widget.target))
                ChoiceChip(
                  avatar: Icon(t.icon, size: 18),
                  label: Text(t.localized(l)),
                  selected: _type == t,
                  onSelected: (on) => setState(() => _type = on ? t : null),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _description,
            // Un minut de dictat són unes 800–900 lletres (el backend n'accepta 2000).
            maxLength: 1000,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: _type == IncidentType.altres ? l.reportDescription : l.reportDescriptionOptional,
              border: const OutlineInputBorder(),
            ),
          ),
          if (widget.transcribe case final transcribe?)
            VoiceDictationButton(transcribe: transcribe, onText: _appendDictation),
          const SizedBox(height: 4),
          if (_photo case final photo?)
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(photo, height: 160, width: double.infinity, fit: BoxFit.cover),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton.filledTonal(
                    tooltip: l.reportRemovePhoto,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _photo = null),
                  ),
                ),
              ],
            )
          else
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.photo_camera),
                  label: Text(l.reportTakePhoto),
                  onPressed: () => _pickPhoto(ImageSource.camera),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.photo_library),
                  label: Text(l.reportGallery),
                  onPressed: () => _pickPhoto(ImageSource.gallery),
                ),
              ),
            ]),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.send),
            label: Text(l.send),
            onPressed: _canSend
                ? () => Navigator.pop(
                    context, IncidentDraft(_type!, _description.text.trim(), _photo))
                : null,
          ),
        ],
      ),
    );
  }
}
