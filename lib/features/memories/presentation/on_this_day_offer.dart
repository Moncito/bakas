import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/router/stays_open.dart';
import 'package:bakas/features/memories/data/on_this_day_notices.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Offers "On this day" notifications once: back in Memories after the
/// first day opened from the card, the phone asks for its permission, and a
/// message says they're on.
class OnThisDayOffer extends ConsumerStatefulWidget {
  const OnThisDayOffer({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<OnThisDayOffer> createState() => _OnThisDayOfferState();
}

class _OnThisDayOfferState extends ConsumerState<OnThisDayOffer> {
  late final GoRouter _router = ref.read(appRouterProvider);
  bool _offered = false;

  @override
  void initState() {
    super.initState();
    _router.routerDelegate.addListener(_check);
    ref.listenManual(onThisDayOfferDueProvider, (_, _) => _check());
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (_offered ||
        !ref.read(onThisDayOfferDueProvider) ||
        _router.openRoute != AppRoute.memories) {
      return;
    }
    _offered = true;
    unawaited(_offer());
  }

  Future<void> _offer() async {
    final on = await ref.read(onThisDayNoticesProvider).offer();
    if (!on || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.l10n.onThisDayTurnedOn)));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
