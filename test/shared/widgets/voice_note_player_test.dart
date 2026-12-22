import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/media/voice_note.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/promises_card.dart';
import 'package:bakas/shared/widgets/voice_note_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../helpers/golden.dart';

final _note = VoiceNote(
  path: 'voice/a.m4a',
  length: const Duration(seconds: 12),
  levels: [for (var i = 0; i < voiceBarCount; i++) (i * 7 + i % 4 * 3) % 10],
);

Widget _app(Widget child) => ProviderScope(
  child: Localizations(
    locale: const Locale('en'),
    delegates: AppLocalizations.localizationsDelegates,
    child: SizedBox(width: 288, child: child),
  ),
);

void main() {
  unawaited(
    goldenTest(
      'VoiceNotePlayer variants',
      pumpBeforeTest: pumpOnce,
      fileName: 'voice_note_player',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios([
          ('memory', _app(VoiceNotePlayer(note: _note))),
          (
            'check-in',
            _app(VoiceNotePlayer(note: _note, outlined: true, onRemove: () {})),
          ),
        ]),
      ),
    ),
  );

  unawaited(
    goldenTest(
      'PromisesCard',
      pumpBeforeTest: pumpOnce,
      fileName: 'promises_card',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios([
          (
            'two promises',
            const PromisesCard(
              promises: [
                (
                  icon: Icons.mic_none_rounded,
                  tile: Color(0xFFFDE8E4),
                  color: Color(0xFFB9321A),
                  title: 'Only when you tap record',
                  body: 'The microphone is off until you start.',
                ),
                (
                  icon: Icons.lock_outline_rounded,
                  tile: Color(0xFFEEE9E1),
                  color: Color(0xFF111008),
                  title: 'Stays on your phone',
                  body: 'Private, like your written notes.',
                ),
              ],
            ),
          ),
        ]),
      ),
    ),
  );
}
