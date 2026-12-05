import 'package:bakas/core/brand.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:flutter/material.dart';

/// Root widget. Switches to `MaterialApp.router` when go_router lands in M1.
class BakasApp extends StatelessWidget {
  const BakasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Brand.wordmark,
      theme: AppTheme.day,
      debugShowCheckedModeBanner: false,
      home: const HomeScreen(),
    );
  }
}
