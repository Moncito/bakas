import 'dart:async';

import 'package:bakas/core/brand.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/auth/presentation/app_icon_tile.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'splash_screen.g.dart';

/// Whether the cold-start Splash still has to play in this app run.
///
/// The router starts on Splash while this is true; Splash sets it to false
/// when it moves on, so it never shows twice in one run.
@Riverpod(keepAlive: true)
class ShowSplash extends _$ShowSplash {
  @override
  bool build() => true;

  /// Splash has played.
  void played() => state = false;
}

// Prototype Splash / Motion: the tile scales in (0–420 ms), the center square
// ignites (350–1050 ms), the wordmark fades up (700–1100 ms); then the app
// continues at 1.2 s.
const int _totalMs = 1200;
const Duration _total = Duration(milliseconds: _totalMs);
const Interval _tileIn = Interval(
  0,
  420 / _totalMs,
  curve: Cubic(0.2, 0.8, 0.2, 1),
);
const Interval _igniteIn = Interval(
  350 / _totalMs,
  1050 / _totalMs,
  curve: Curves.easeOut,
);
const Interval _wordmarkIn = Interval(
  700 / _totalMs,
  1100 / _totalMs,
  curve: Curves.easeOut,
);
const double _tileStartScale = 0.6;
const double _wordmarkRise = 8;
const double _wordmarkGap = 28;

/// The prototype's Splash: the app icon's center square ignites and the
/// wordmark fades in, then the app continues to wherever the sign-in state
/// sends it (Home, Welcome or Username).
///
/// Always dark, like the native launch screen before it. Tap anywhere to
/// skip; with Reduce Motion it shows the final frame and moves on at once.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _total,
  );
  bool _started = false;
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _continue());
    } else {
      _controller.addStatusListener((status) {
        if (status == AnimationStatus.completed) _continue();
      });
      unawaited(_controller.forward());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Home; the auth redirect turns that into Welcome or Username when
  /// needed.
  void _continue() {
    if (_done || !mounted) return;
    _done = true;
    ref.read(showSplashProvider.notifier).played();
    context.goNamed(AppRoute.home.name);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.night,
      child: Builder(
        builder: (context) {
          return SystemBars(
            child: Scaffold(
              backgroundColor: SplashColors.background,
              body: Semantics(
                container: true,
                button: true,
                label: context.l10n.splashSemantics,
                excludeSemantics: true,
                onTap: _continue,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: _continue,
                  child: SizedBox.expand(
                    child: Center(
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) => _frame(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _frame(BuildContext context) {
    final v = _controller.value;
    final tile = _tileIn.transform(v);
    final wordmark = _wordmarkIn.transform(v);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: tile,
          child: Transform.scale(
            scale: _tileStartScale + (1 - _tileStartScale) * tile,
            child: AppIconTile.splash(ignite: _igniteIn.transform(v)),
          ),
        ),
        const SizedBox(height: _wordmarkGap),
        Opacity(
          opacity: wordmark,
          child: Transform.translate(
            offset: Offset(0, _wordmarkRise * (1 - wordmark)),
            child: Text(
              Brand.wordmark,
              style: context.bakasText.splashWordmark,
              textScaler: headlineTextScaler(context),
            ),
          ),
        ),
      ],
    );
  }
}
