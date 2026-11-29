import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:record/record.dart';

import '../audio/wav.dart';
import '../data/api/api_client.dart' show ApiException;
import '../l10n/l10n.dart';

/// Passa una nota de veu (WAV) a text. A l'app és el backend amb Gemini.
typedef Transcribe = Future<String> Function(Uint8List wav);

/// Botó de micròfon per dictar un text: grava, l'envia a [transcribe] i
/// passa el resultat a [onText]. Mostra al costat què està fent o l'error.
class VoiceDictationButton extends StatefulWidget {
  const VoiceDictationButton({
    super.key,
    required this.transcribe,
    required this.onText,
    this.recorderFactory,
  });

  final Transcribe transcribe;
  final ValueChanged<String> onText;

  /// Per als tests: el gravador (per defecte, el micròfon de veritat).
  final AudioRecorder Function()? recorderFactory;

  /// Màxim per nota (unes 2 MB en WAV): després s'atura sola.
  static const maxSeconds = 60;

  @override
  State<VoiceDictationButton> createState() => _VoiceDictationButtonState();
}

enum _Status { idle, recording, transcribing }

class _VoiceDictationButtonState extends State<VoiceDictationButton> {
  static const _sampleRate = 16000;

  _Status _status = _Status.idle;
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _chunks;
  final _pcm = BytesBuilder(copy: false);
  Timer? _timer;
  int _seconds = 0;
  String? _error;

  Future<void> _start() async {
    setState(() => _error = null);
    final recorder = (widget.recorderFactory ?? AudioRecorder.new)();
    try {
      if (!await recorder.hasPermission()) {
        await recorder.dispose();
        if (mounted) _fail(context.l10n.dictateNoPermission);
        return;
      }
      _pcm.clear();
      final stream = await recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _sampleRate,
        numChannels: 1,
      ));
      _recorder = recorder;
      _chunks = stream.listen(_pcm.add);
      _seconds = 0;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _seconds++);
        if (_seconds >= VoiceDictationButton.maxSeconds) _stop();
      });
      setState(() => _status = _Status.recording);
    } catch (_) {
      await recorder.dispose();
      if (mounted) _fail(context.l10n.dictateMicFailed);
    }
  }

  Future<void> _stop() async {
    _timer?.cancel();
    final recorder = _recorder;
    if (recorder == null) return;
    _recorder = null;
    await recorder.stop();
    await _chunks?.cancel();
    _chunks = null;
    await recorder.dispose();

    final pcm = _pcm.takeBytes();
    if (pcm.length < _sampleRate) {
      // Menys de mig segon (2 bytes per mostra): segurament un toc sense voler.
      if (mounted) _fail(context.l10n.dictateTooShort);
      return;
    }
    if (!mounted) return;
    setState(() => _status = _Status.transcribing);
    try {
      final text = await widget.transcribe(pcm16ToWav(pcm, sampleRate: _sampleRate));
      if (mounted) widget.onText(text);
      if (mounted) setState(() => _status = _Status.idle);
    } on ApiException catch (e) {
      if (mounted) _fail(e.localized(context.l10n));
    } catch (_) {
      if (mounted) _fail(context.l10n.dictateFailed);
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _status = _Status.idle;
      _error = message;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _chunks?.cancel();
    _recorder?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final (Widget button, String? label) = switch (_status) {
      _Status.idle => (
          IconButton.filledTonal(
            tooltip: l.dictateTooltip,
            icon: const Icon(Icons.mic),
            onPressed: _start,
          ),
          _error == null ? l.dictateHint : null,
        ),
      _Status.recording => (
          IconButton.filled(
            tooltip: l.dictateStop,
            style: IconButton.styleFrom(backgroundColor: theme.colorScheme.error),
            icon: const Icon(Icons.stop),
            onPressed: _stop,
          ),
          l.dictateRecording('${_seconds ~/ 60}:${(_seconds % 60).toString().padLeft(2, '0')}'),
        ),
      _Status.transcribing => (
          const SizedBox.square(
            dimension: 40,
            child: Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator()),
          ),
          l.dictateTranscribing,
        ),
    };
    return Row(children: [
      button,
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          _error ?? label ?? '',
          style: _error != null
              ? TextStyle(color: theme.colorScheme.error)
              : theme.textTheme.bodySmall,
        ),
      ),
    ]);
  }
}
