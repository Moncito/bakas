import 'package:bakas/l10n/gen/app_localizations.dart';
import 'package:flutter/widgets.dart';

export 'package:bakas/l10n/gen/app_localizations.dart';

/// Short access to the generated strings: `context.l10n.appTitle`.
extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
