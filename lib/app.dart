import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Root widget. Switches to `MaterialApp.router` when go_router lands in M1.
class BakasApp extends StatelessWidget {
  const BakasApp({super.key, this.locale});

  /// Forces a locale (tests, future in-app language setting).
  /// When null, the device locale is used, falling back to English.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      theme: AppTheme.day,
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomeScreen(),
    );
  }
}
