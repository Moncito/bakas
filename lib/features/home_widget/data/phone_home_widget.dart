import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

/// The Bakas widget on the phone's home screen. Overridden in tests.
final Provider<PhoneHomeWidget> phoneHomeWidgetProvider =
    Provider<PhoneHomeWidget>((ref) => const PhoneHomeWidget());

/// Hands the widget what to show and hears when it's tapped.
class PhoneHomeWidget {
  const PhoneHomeWidget();

  /// The App Group the app and its iPhone widget share; also in
  /// `ios/Runner/Runner.entitlements` and `ios/BakasWidget`.
  static const String _appGroup = 'group.com.blacksaint.bakas';
  static const String _iosKind = 'BakasWidget';
  static const String _androidProvider =
      'com.blacksaint.bakas.BakasWidgetProvider';

  /// Where the widgets read the JSON.
  static const String _key = 'grid';

  /// Shows [json] (see `homeWidgetJson`) and redraws at [midnights]. iOS
  /// works the midnights out itself.
  Future<void> show(String json, {required List<DateTime> midnights}) async {
    try {
      if (Platform.isIOS) await HomeWidget.setAppGroupId(_appGroup);
      await HomeWidget.saveWidgetData<String>(_key, json);
      await HomeWidget.updateWidget(
        iOSName: _iosKind,
        qualifiedAndroidName: _androidProvider,
      );
      if (Platform.isAndroid) {
        await HomeWidget.scheduleWidgetUpdates(
          midnights,
          qualifiedAndroidName: _androidProvider,
        );
      }
    } on PlatformException {
      // The widget is an extra: it keeps what it had, the app carries on.
    } on MissingPluginException {
      // A platform without home-screen widgets.
    }
  }

  /// Taps on the widget while Bakas is running. A tap that starts it lands
  /// on Today anyway.
  Stream<void> get taps => HomeWidget.widgetClicked
      .where((uri) => uri != null)
      .handleError((_) {}, test: (e) => e is MissingPluginException);
}
