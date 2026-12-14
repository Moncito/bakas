/// Keys for crash reports (Sentry) and usage analytics (PostHog), from
/// `--dart-define-from-file=.env`. Both are public client keys, safe in the
/// app. Left empty, each stays off: nothing is set up, nothing is sent.
abstract final class MonitoringConfig {
  static const String sentryDsn = String.fromEnvironment('SENTRY_DSN');
  static const String posthogApiKey = String.fromEnvironment('POSTHOG_API_KEY');

  /// PostHog's EU cloud, unless `.env` says otherwise.
  static const String posthogHost = String.fromEnvironment(
    'POSTHOG_HOST',
    defaultValue: 'https://eu.i.posthog.com',
  );

  static bool get hasSentry => sentryDsn.isNotEmpty;
  static bool get hasPosthog => posthogApiKey.isNotEmpty;
}
