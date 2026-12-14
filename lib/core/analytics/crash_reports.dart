import 'dart:async';

import 'package:bakas/core/analytics/monitoring_config.dart';
import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Whether crash reports may be sent right now — follows Settings › "Share
/// anonymous usage". Read by Sentry's `beforeSend` for every report.
bool crashReportsEnabled = true;

/// Runs the app with Sentry catching crashes, if a DSN is set; otherwise
/// just runs it.
///
/// Reports carry the error and stack trace only: no personal data
/// (`sendDefaultPii` off), no screenshots, no performance tracing.
Future<void> runWithCrashReports(void Function() appRunner) async {
  if (!MonitoringConfig.hasSentry) {
    appRunner();
    return;
  }
  await SentryFlutter.init((options) {
    options
      ..dsn = MonitoringConfig.sentryDsn
      ..environment = kReleaseMode ? 'production' : 'development'
      ..sendDefaultPii = false
      ..attachScreenshot = false
      ..tracesSampleRate = 0
      ..beforeSend = (event, hint) => crashReportsEnabled ? event : null;
  }, appRunner: appRunner);
}
