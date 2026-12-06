import 'dart:async';
import 'dart:io';

import 'package:alchemist/alchemist.dart';

/// Golden test setup (alchemist).
///
/// * CI goldens (text drawn as blocks) run everywhere, including GitHub
///   Actions, and render the same on every OS.
/// * Platform goldens (real fonts) run locally only — CI sets `CI=true`.
///
/// Update after an intended UI change: `flutter test --update-goldens`.
Future<void> testExecutable(FutureOr<void> Function() testMain) {
  final onCi = Platform.environment.containsKey('CI');
  return AlchemistConfig.runWithConfig(
    config: AlchemistConfig(
      platformGoldensConfig: PlatformGoldensConfig(enabled: !onCi),
    ),
    run: () async => testMain(),
  );
}
