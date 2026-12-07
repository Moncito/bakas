import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'today.g.dart';

/// Today's calendar day on this device (from [clockProvider], so tests can
/// pin it).
@riverpod
LocalDate today(Ref ref) => LocalDate.fromDateTime(ref.watch(clockProvider)());
