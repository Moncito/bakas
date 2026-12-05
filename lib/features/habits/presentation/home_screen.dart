import 'package:bakas/core/brand.dart';
import 'package:flutter/material.dart';

/// Placeholder home screen for M0. Replaced by the real Home in M2.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Text(
          Brand.wordmark,
          style: Theme.of(context).textTheme.displayMedium,
        ),
      ),
    );
  }
}
