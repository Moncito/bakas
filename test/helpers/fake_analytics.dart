import 'package:bakas/core/analytics/analytics.dart';

/// In-memory [Analytics]: records what would be sent.
class FakeAnalytics implements Analytics {
  final List<(String, Map<String, Object>)> events = [];
  final List<String> identified = [];
  int resets = 0;
  bool? enabled;

  /// The names of the events sent, in order.
  List<String> get names => [for (final (name, _) in events) name];

  /// The properties of the last [event] sent.
  Map<String, Object>? last(String event) =>
      events.lastWhere((e) => e.$1 == event, orElse: () => (event, {})).$2;

  @override
  Future<void> identify(String userId) async => identified.add(userId);

  @override
  Future<void> reset() async => resets++;

  @override
  Future<void> capture(String event, [Map<String, Object>? properties]) async =>
      events.add((event, properties ?? const {}));

  @override
  Future<void> setEnabled({required bool enabled}) async =>
      this.enabled = enabled;
}
