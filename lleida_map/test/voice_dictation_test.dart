import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lleida_civic/audio/wav.dart';
import 'package:lleida_civic/data/api/api_client.dart';
import 'package:lleida_civic/data/api/api_transcriber.dart';
import 'package:lleida_civic/l10n/l10n.dart';
import 'package:lleida_civic/models/incident.dart';
import 'package:lleida_civic/screens/report_incident_sheet.dart';
import 'package:lleida_civic/screens/voice_dictation_button.dart';
import 'package:record/record.dart';

/// Un micròfon fals: dona un segon de "veu" (32.000 bytes de PCM a 16 kHz).
class FakeRecorder extends Fake implements AudioRecorder {
  FakeRecorder({this.permission = true});
  final bool permission;
  final _controller = StreamController<Uint8List>();
  RecordConfig? config;

  @override
  Future<bool> hasPermission({bool request = true}) async => permission;

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    this.config = config;
    _controller.add(Uint8List(32000));
    return _controller.stream;
  }

  @override
  Future<String?> stop() async {
    unawaited(_controller.close()); // com el real: el flux es tanca després d'aturar
    return null;
  }

  @override
  Future<void> dispose() async {}
}

Future<void> _pumpSheet(WidgetTester tester, {Transcribe? transcribe, FakeRecorder? recorder}) async {
  tester.view.physicalSize = const Size(400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ca'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: transcribe == null
          ? const ReportIncidentSheet(target: IncidentTarget.street)
          : _SheetWithFakeMic(transcribe: transcribe, recorder: recorder!),
    ),
  ));
}

/// El formulari, però amb el botó de micròfon fent servir el gravador fals.
class _SheetWithFakeMic extends StatelessWidget {
  const _SheetWithFakeMic({required this.transcribe, required this.recorder});
  final Transcribe transcribe;
  final FakeRecorder recorder;

  @override
  Widget build(BuildContext context) {
    final controller = TextEditingController(text: 'Al carrer Major.');
    return Column(children: [
      TextField(controller: controller),
      VoiceDictationButton(
        transcribe: transcribe,
        recorderFactory: () => recorder,
        onText: (t) => controller.text = '${controller.text} $t',
      ),
    ]);
  }
}

/// Atura la gravació i deixa acabar la cadena d'awaits del gravador amb temps
/// real (dins del temps simulat dels tests s'hi queda a mitges).
Future<void> _stopAndSettle(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.tap(find.byTooltip('Atura i transcriu'));
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });
  await tester.pumpAndSettle();
}

void main() {
  test('PCM is wrapped in a valid 16 kHz mono WAV header', () {
    final wav = pcm16ToWav(Uint8List(32000));
    expect(wav.length, 44 + 32000);
    expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
    expect(ascii.decode(wav.sublist(8, 16)), 'WAVEfmt ');
    final h = ByteData.sublistView(wav);
    expect(h.getUint16(22, Endian.little), 1); // mono
    expect(h.getUint32(24, Endian.little), 16000); // Hz
    expect(h.getUint32(40, Endian.little), 32000); // bytes de dades
  });

  test('the transcriber sends the WAV and the language to POST /transcriptions', () async {
    late http.BaseRequest sent;
    late String body;
    final api = ApiClient(
      baseUrl: 'http://api.test',
      httpClient: MockClient((req) async {
        sent = req;
        body = latin1.decode(req.bodyBytes);
        return http.Response(jsonEncode({'text': ' Hi ha un forat. '}), 200);
      }),
    );
    final text = await ApiTranscriber(api).transcribe(pcm16ToWav(Uint8List(100)), language: 'es');
    expect(text, 'Hi ha un forat.');
    expect(sent.url.path, '/transcriptions');
    expect(body, contains('name="audio"; filename="nota-de-veu.wav"'));
    expect(body, contains('content-type: audio/wav'));
    expect(body, contains('name="language"\r\n\r\nes'));
  });

  testWidgets('without a transcriber there is no mic in the report form', (tester) async {
    await _pumpSheet(tester);
    expect(find.byType(VoiceDictationButton), findsNothing);
  });

  testWidgets('record, stop and the transcription is appended', (tester) async {
    Uint8List? received;
    final recorder = FakeRecorder();
    await _pumpSheet(
      tester,
      recorder: recorder,
      transcribe: (wav) async {
        received = wav;
        return 'Hi ha un forat a la vorera.';
      },
    );

    await tester.tap(find.byTooltip('Dicta la descripció'));
    await tester.pump();
    expect(find.textContaining('Gravant…'), findsOneWidget);
    expect(recorder.config!.encoder, AudioEncoder.pcm16bits);
    expect(recorder.config!.sampleRate, 16000);

    await _stopAndSettle(tester);

    expect(received!.length, 44 + 32000); // un WAV amb el segon gravat
    expect(find.text('Al carrer Major. Hi ha un forat a la vorera.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('backend errors are shown next to the mic', (tester) async {
    await _pumpSheet(
      tester,
      recorder: FakeRecorder(),
      transcribe: (_) async => throw const ApiException(503, 'transcription_unavailable'),
    );
    await tester.tap(find.byTooltip('Dicta la descripció'));
    await tester.pump();
    await _stopAndSettle(tester);
    expect(find.text('El dictat per veu no està disponible ara mateix'), findsOneWidget);
  });

  testWidgets('without microphone permission it says so', (tester) async {
    await _pumpSheet(tester, recorder: FakeRecorder(permission: false), transcribe: (_) async => 'x');
    await tester.tap(find.byTooltip('Dicta la descripció'));
    await tester.pumpAndSettle();
    expect(find.text('Cal permís per fer servir el micròfon'), findsOneWidget);
  });
}
