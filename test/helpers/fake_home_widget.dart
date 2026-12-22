import 'dart:async';

import 'package:bakas/features/home_widget/data/phone_home_widget.dart';

/// A home-screen widget that remembers what it was given.
class FakeHomeWidget implements PhoneHomeWidget {
  final List<String> shown = [];
  List<DateTime> midnights = const [];
  final _taps = StreamController<void>.broadcast();

  void tap() => _taps.add(null);

  @override
  Future<void> show(String json, {required List<DateTime> midnights}) async {
    shown.add(json);
    this.midnights = midnights;
  }

  @override
  Stream<void> get taps => _taps.stream;
}
