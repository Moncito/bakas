import 'dart:async';
import 'dart:io';

import 'package:alchemist/alchemist.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Golden test setup (alchemist).
///
/// * CI goldens (text drawn as blocks) run everywhere, including GitHub
///   Actions. They're generated on macOS, and Linux anti-aliases rounded
///   corners and thin strokes a few pixels differently (up to 0.76 % seen,
///   on the tab glyphs), so on CI up to [_ciTolerance] of the pixels may
///   differ — well below a real layout or color change.
/// * Platform goldens (real fonts) run locally only — CI sets `CI=true`.
///
/// Update after an intended UI change: `flutter test --update-goldens`.
Future<void> testExecutable(FutureOr<void> Function() testMain) {
  final onCi = Platform.environment.containsKey('CI');
  final comparator = goldenFileComparator;
  if (onCi && comparator is LocalFileComparator) {
    goldenFileComparator = _TolerantComparator(
      Uri.parse('${comparator.basedir}flutter_test_config.dart'),
    );
  }
  return AlchemistConfig.runWithConfig(
    config: AlchemistConfig(
      platformGoldensConfig: PlatformGoldensConfig(enabled: !onCi),
    ),
    run: () async => testMain(),
  );
}

/// Fraction of differing pixels accepted on CI (1 %).
const double _ciTolerance = 0.01;

class _TolerantComparator extends LocalFileComparator {
  _TolerantComparator(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= _ciTolerance) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}
