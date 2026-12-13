import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Opens Settings from the You tab (prototype Profile, top right).
class ProfileSettingsButton extends StatelessWidget {
  const ProfileSettingsButton({super.key});

  @override
  Widget build(BuildContext context) => BakasIconButton(
    icon: Icons.tune_rounded,
    semanticLabel: context.l10n.profileSettings,
    onPressed: () => context.goNamed(AppRoute.settings.name),
  );
}
