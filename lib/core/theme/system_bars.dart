import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The status and navigation bar style for a [brightness] of screen: light
/// icons on dark screens, dark icons on light ones, over a transparent bar.
SystemUiOverlayStyle systemBarsFor(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    // Android reads the icon brightness, iOS the bar's.
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarIconBrightness: dark
        ? Brightness.light
        : Brightness.dark,
  );
}

/// Styles the phone's status and navigation bars to match the current
/// [Theme] below it.
///
/// No screen has an AppBar (which would normally do this), so the app wraps
/// everything in one, and screens with their own look — Welcome is always
/// dark — wrap themselves again inside their theme.
class SystemBars extends StatelessWidget {
  const SystemBars({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: systemBarsFor(Theme.of(context).brightness),
    child: child,
  );
}
