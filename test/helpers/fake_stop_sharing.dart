import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/data/stop_sharing.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// One "Stop sharing" that was asked for.
typedef StopSharingCall = ({String habitId, LocalDate date, bool onServer});

/// "Stop sharing" that only writes [calls] down and ends as [result].
Override fakeStopSharing(
  List<StopSharingCall> calls,
  StopSharingResult result,
) => stopSharingProvider.overrideWithValue(_FakeStopSharing(calls, result));

class _FakeStopSharing implements StopSharing {
  _FakeStopSharing(this._calls, this._result);

  final List<StopSharingCall> _calls;
  final StopSharingResult _result;

  @override
  Future<StopSharingResult> call({
    required String habitId,
    required LocalDate date,
    bool onServer = false,
  }) async {
    _calls.add((habitId: habitId, date: date, onServer: onServer));
    return _result;
  }
}
