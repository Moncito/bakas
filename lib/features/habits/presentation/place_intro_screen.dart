import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/place/locator.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/features/habits/presentation/access_intro.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// "Add this place?" — what the phone's location is for, shown the first
/// time Place is tapped on the check-in sheet, before the system prompt
/// (decided Dec 2026). Pops `true` once the prompt was answered.
class PlaceIntroScreen extends ConsumerStatefulWidget {
  const PlaceIntroScreen({super.key});

  @override
  ConsumerState<PlaceIntroScreen> createState() => _PlaceIntroScreenState();
}

class _PlaceIntroScreenState extends ConsumerState<PlaceIntroScreen> {
  bool _asking = false;

  Future<void> _continue() async {
    setState(() => _asking = true);
    final settings = ref.read(appDatabaseProvider).settingsDao;
    try {
      // Either answer goes back to the sheet; it says how to turn location
      // on if it's off.
      await ref.read(locatorProvider).askPermission();
    } finally {
      await settings.setValue(SettingsKeys.placeExplained, 'true');
      if (mounted) context.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    return AccessIntro(
      title: l10n.placeIntroTitle,
      titleEmphasis: l10n.placeIntroTitleEmphasis,
      body: l10n.placeIntroBody,
      promises: [
        (
          icon: Icons.place_outlined,
          tile: p.accentSoft,
          color: p.accentInk,
          title: l10n.placePromiseTapTitle,
          body: l10n.placePromiseTapBody,
        ),
        (
          icon: Icons.lock_outline_rounded,
          tile: p.surface,
          color: p.ink,
          title: l10n.placePromisePrivateTitle,
          body: l10n.placePromisePrivateBody,
        ),
        (
          icon: Icons.wb_cloudy_outlined,
          tile: p.glow1,
          color: p.glow4,
          title: l10n.placePromiseWeatherTitle,
          body: l10n.placePromiseWeatherBody,
        ),
      ],
      continueLabel: l10n.voiceIntroContinue,
      asking: _asking,
      onContinue: _continue,
    );
  }
}
