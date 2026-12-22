import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/habits/presentation/check_in_done_screen.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/habits/presentation/voice_record_screen.dart';
import 'package:bakas/shared/widgets/voice_note_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_voice.dart';
import '../../../helpers/pump_app.dart';

final _today = LocalDate.parse('2026-12-06');

void main() {
  late AppDatabase db;
  late FakeVoice voice;
  late String habit;

  setUp(() async {
    db = openTestDatabase();
    voice = FakeVoice();
    habit = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Read',
      icon: 'book',
      color: '#2AA8E8',
      now: DateTime.utc(2026),
    );
  });

  /// Opens the check-in sheet and taps Voice note.
  Future<void> open(WidgetTester tester, {bool explained = true}) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    if (explained) {
      await db.settingsDao.setValue(SettingsKeys.voiceExplained, 'true');
    }
    final start = tester.binding.clock.now();
    final container = await pumpBakasApp(
      tester,
      database: db,
      voice: voice,
      clock: () => DateTime(
        2026,
        12,
        6,
        12,
      ).add(tester.binding.clock.now().difference(start)),
    );
    container.read(appRouterProvider).go('/check-in');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voice note'));
    await tester.pumpAndSettle();
    expect(find.byType(VoiceRecordScreen), findsOneWidget);
  }

  Future<void> tapLabel(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await tester.pump();
    await tester.pump();
  }

  Future<void> recordFor(WidgetTester tester, Duration length) async {
    await tapLabel(tester, 'Start recording');
    for (var i = 0; i < length.inMilliseconds ~/ 100; i++) {
      voice.levels.add(0.5);
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('explains the microphone once, before the prompt', (
    tester,
  ) async {
    await open(tester, explained: false);

    expect(
      find.text('Record a voice note?', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Stays on your phone'), findsOneWidget);
    expect(find.text('Never uploaded'), findsOneWidget);
    expect(voice.recorder, isEmpty);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // The prompt was asked; nothing records until record is tapped.
    expect(voice.recorder, ['ask']);
    expect(find.text('0:00'), findsOneWidget);
    expect(find.bySemanticsLabel('Start recording'), findsOneWidget);
  });

  testWidgets('records, saves with the check-in and plays back', (
    tester,
  ) async {
    await open(tester);
    await recordFor(tester, const Duration(seconds: 3));
    expect(find.text('0:03'), findsOneWidget);
    await tapLabel(tester, 'Stop recording');
    expect(voice.recorder, ['ask', 'start', 'stop']);
    await tapLabel(tester, 'Save');
    await tester.pumpAndSettle();

    // Back on the sheet with the note in place of its tile.
    expect(find.byType(VoiceRecordScreen), findsNothing);
    expect(find.byType(VoiceNotePlayer), findsOneWidget);
    expect(find.text('Voice note'), findsNothing);
    expect(find.text('0:03'), findsOneWidget);
    await tapLabel(tester, 'Play voice note');
    expect(find.bySemanticsLabel('Pause voice note'), findsOneWidget);

    await tester.tap(find.text('Light up today'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckInDoneScreen), findsOneWidget);
    expect(find.text('+1 VOICE NOTE'), findsOneWidget);

    final saved = (await tester.runAsync(
      () => db.checkInsDao.watchDay('u1', _today).first,
    ))!.single;
    expect(saved.voicePath, 'voice/test-0.m4a');
    expect(saved.voiceMs, inInclusiveRange(2900, 3100));
    expect(saved.voiceLevels, hasLength(32));
    expect(voice.store.removed, isEmpty);
  });

  testWidgets('stops by itself after a minute', (tester) async {
    await open(tester);
    await recordFor(tester, const Duration(seconds: 61));

    expect(find.text('1:00'), findsOneWidget);
    expect(voice.recorder, ['ask', 'start', 'stop']);
    expect(find.bySemanticsLabel('Record again'), findsOneWidget);
  });

  testWidgets('start over replaces the recording', (tester) async {
    await open(tester);
    await recordFor(tester, const Duration(seconds: 2));
    await tapLabel(tester, 'Start over');

    expect(voice.recorder, ['ask', 'start', 'ask', 'cancel', 'start']);
    expect(voice.store.discarded, ['temp-0']);
    expect(find.text('0:00'), findsOneWidget);
  });

  testWidgets('a slip of the finger is not kept', (tester) async {
    await open(tester);
    await recordFor(tester, const Duration(milliseconds: 300));
    await tapLabel(tester, 'Stop recording');

    expect(find.bySemanticsLabel('Start recording'), findsOneWidget);
    expect(voice.store.discarded, ['temp-0']);
  });

  testWidgets('a call keeps what was recorded', (tester) async {
    await open(tester);
    await recordFor(tester, const Duration(seconds: 2));
    voice.interruptions.add(null);
    await tester.pump();
    await tester.pump();

    expect(voice.recorder.last, 'stop');
    expect(find.bySemanticsLabel('Record again'), findsOneWidget);
  });

  testWidgets('cancelling turns the microphone off and keeps nothing', (
    tester,
  ) async {
    await open(tester);
    await recordFor(tester, const Duration(seconds: 2));
    await tester.tap(find.bySemanticsLabel('Cancel recording'));
    await tester.pumpAndSettle();

    expect(find.byType(CheckInSheet), findsOneWidget);
    expect(find.byType(VoiceNotePlayer), findsNothing);
    expect(voice.recorder.last, 'cancel');
    expect(voice.store.discarded, ['temp-0']);
  });

  testWidgets('says how to turn the microphone on when refused', (
    tester,
  ) async {
    voice.allowed = false;
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Start recording'));
    await tester.pumpAndSettle();

    expect(find.text('Microphone is off for Bakas'), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);
    expect(voice.recorder, ['ask']);
  });

  testWidgets('says so when recording fails', (tester) async {
    voice.startFails = true;
    await open(tester);
    await tapLabel(tester, 'Start recording');
    await tester.pumpAndSettle();

    expect(find.text('Couldn’t record. Please try again.'), findsOneWidget);
    expect(find.bySemanticsLabel('Start recording'), findsOneWidget);
  });

  testWidgets('removing or closing the sheet deletes the recording', (
    tester,
  ) async {
    await open(tester);
    await recordFor(tester, const Duration(seconds: 2));
    await tapLabel(tester, 'Stop recording');
    await tapLabel(tester, 'Save');
    await tester.pumpAndSettle();
    await tapLabel(tester, 'Remove voice note');

    expect(find.byType(VoiceNotePlayer), findsNothing);
    expect(find.text('Voice note'), findsOneWidget);
    expect(voice.store.removed, ['voice/test-0.m4a']);
  });

  testWidgets('a new voice note deletes the one it replaces', (tester) async {
    await db.checkInsDao.checkIn(
      habitId: habit,
      userId: 'u1',
      date: _today,
      voice: testVoiceNote('voice/old.m4a'),
    );
    await open(tester);
    await recordFor(tester, const Duration(seconds: 2));
    await tapLabel(tester, 'Stop recording');
    await tapLabel(tester, 'Save');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light up today'));
    await tester.pumpAndSettle();

    expect(voice.store.removed, ['voice/old.m4a']);
  });
}
