import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Theme × text-scale combinations every shared widget is captured in
/// (PROJECT_PLAN.md §9: day + night, small + large text).
const List<({String name, bool night, double scale})> _variants = [
  (name: 'day', night: false, scale: 1.0),
  (name: 'night', night: true, scale: 1.0),
  (name: 'day · 1.5×', night: false, scale: 1.5),
];

/// One scenario per variant for each `(name, widget)` in [cases].
List<GoldenTestScenario> themedScenarios(
  List<(String, Widget)> cases, {
  double width = 320,
}) {
  return [
    for (final (name, child) in cases)
      for (final v in _variants)
        GoldenTestScenario(
          name: '$name · ${v.name}',
          constraints: BoxConstraints(maxWidth: width),
          child: _Themed(night: v.night, scale: v.scale, child: child),
        ),
  ];
}

class _Themed extends StatelessWidget {
  const _Themed({
    required this.night,
    required this.scale,
    required this.child,
  });

  final bool night;
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = night ? AppTheme.night : AppTheme.day;
    return Theme(
      data: theme,
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: ColoredBox(
          color: theme.scaffoldBackgroundColor,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    );
  }
}
