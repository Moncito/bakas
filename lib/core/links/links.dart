import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Pages and places outside the app.
abstract final class BakasLinks {
  /// Privacy Policy and Terms, published from `legal/` with GitHub Pages
  /// until Bakas has its own domain.
  static final Uri privacy = Uri.parse(
    'https://moncito.github.io/bakas/privacy/',
  );
  static final Uri terms = Uri.parse('https://moncito.github.io/bakas/terms/');

  /// The weather service, credited next to its data.
  static final Uri openMeteo = Uri.parse('https://open-meteo.com/');

  /// This app's page in the iOS Settings app (camera access and so on).
  static final Uri appSettings = Uri.parse('app-settings:');
}

/// Opens [uri] — web pages in the in-app browser view, anything else in
/// the app that handles it. Returns false if nothing could open it.
typedef OpenLink = Future<bool> Function(Uri uri);

/// Opens links with `url_launcher`. Overridden in tests.
final Provider<OpenLink> openLinkProvider = Provider<OpenLink>(
  (ref) => (uri) async {
    try {
      return await launchUrl(
        uri,
        mode: uri.scheme == 'https'
            ? LaunchMode.inAppBrowserView
            : LaunchMode.externalApplication,
      );
    } on Object {
      return false;
    }
  },
);
