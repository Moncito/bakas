import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Root widget: day/night theme, localization and the app router.
class BakasApp extends ConsumerWidget {
  const BakasApp({super.key, this.locale});

  /// Forces a locale (tests, future in-app language setting).
  /// When null, the device locale is used, falling back to English.
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appTitle,
      theme: AppTheme.day,
      darkTheme: AppTheme.night,
      // Night hours force the night theme; otherwise follow the phone.
      themeMode: ref.watch(ambientNightProvider)
          ? ThemeMode.dark
          : ThemeMode.system,
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
