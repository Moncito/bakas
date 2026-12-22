import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'today.g.dart';

/// Today's calendar day on this device (from [clockProvider], so tests can
/// pin it). Read again when the app comes back to the front: a new day may
/// have started.
@riverpod
LocalDate today(Ref ref) {
  final resume = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(resume.dispose);
  return LocalDate.fromDateTime(ref.watch(clockProvider)());
}
