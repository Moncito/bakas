import 'package:bakas/core/router/app_route.dart';
import 'package:flutter/material.dart';

/// Temporary screen for a route whose real screen isn't built yet.
///
/// Shows the route's code name (not user copy) so navigation can be checked
/// by hand. Each stub is replaced when its screen is built from the design.
class StubScreen extends StatelessWidget {
  const StubScreen({required this.route, this.actions, super.key});

  final AppRoute route;

  /// Ways onward that already exist (You: the Settings button).
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(actions: actions),
      body: Center(
        child: Text(
          route.name,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }
}
