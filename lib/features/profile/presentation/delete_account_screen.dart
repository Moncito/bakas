import 'dart:async';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/auth/presentation/auth_messages.dart';
import 'package:bakas/features/profile/data/account_deletion.dart';
import 'package:bakas/features/profile/presentation/export_data.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/bakas_text_field.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Whether [typed] confirms deleting [username]'s account: their handle,
/// with or without the `@`, ignoring case and spaces around it.
bool confirmsDeletion(String typed, String username) {
  final value = typed.trim().toLowerCase();
  final name = username.toLowerCase();
  return value == name || value == '@$name';
}

/// Delete account (v1 prototype DeleteAccount; PROJECT_PLAN §6.2).
///
/// Says what is deleted, asks for the user's @handle, then deletes the
/// account on the server and erases this phone's copy; signing out then
/// takes the app to Welcome. The prototype's friends line waits for
/// friends (v1.1).
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _confirm = TextEditingController();
  bool _deleting = false;
  String? _error;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  void _leave() => context.canPop()
      ? context.pop()
      : context.goNamed(AppRoute.settings.name);

  Future<void> _delete(String userId) async {
    final l10n = context.l10n;
    setState(() {
      _deleting = true;
      _error = null;
    });
    unawaited(HapticFeedback.mediumImpact());
    try {
      await ref.read(accountDeletionProvider).delete(userId);
    } on NetworkFailure {
      if (mounted) setState(() => _error = l10n.deleteOffline);
    } on Object {
      if (mounted) setState(() => _error = l10n.deleteFailed);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final user = ref.watch(signedInUserProvider);
    final handle = '@${user?.username ?? ''}';
    final confirmed =
        user != null && confirmsDeletion(_confirm.text, user.username);

    final label = l10n.deleteConfirmLabel(handle);
    final handleAt = label.indexOf(handle);
    final labelStyle = textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation.weight(600)],
      letterSpacing: 0,
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.sm,
                Spacing.md,
                0,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: BakasIconButton(
                  icon: Icons.chevron_left_rounded,
                  semanticLabel: l10n.deleteBack,
                  onPressed: _deleting ? null : _leave,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.md,
                  Spacing.mlg,
                  Spacing.md,
                  Spacing.md,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: EmphasizedText(
                            l10n.deleteTitle,
                            emphasis: l10n.deleteTitleEmphasis,
                            style: context.bakasText.screenTitle,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.deleteBody,
                          style: textTheme.bodyMedium!.copyWith(
                            color: p.inkBody,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _WhatHappens(
                    lines: [l10n.deleteServerData, l10n.deletePhoneData],
                  ),
                  const SizedBox(height: Spacing.smd),
                  ExportData(
                    builder: (context, {required busy, required onTap}) =>
                        _ExportFirst(busy: busy, onTap: onTap),
                  ),
                  const SizedBox(height: 18),
                  if (handleAt < 0)
                    Text(label, style: labelStyle)
                  else
                    Text.rich(
                      TextSpan(
                        style: labelStyle,
                        children: [
                          TextSpan(text: label.substring(0, handleAt)),
                          TextSpan(text: handle, style: labelStyle.mono),
                          TextSpan(
                            text: label.substring(handleAt + handle.length),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: Spacing.sm),
                  BakasTextField(
                    controller: _confirm,
                    hint: handle,
                    style: textTheme.bodyMedium!.mono,
                    autocorrect: false,
                    enabled: !_deleting,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() => _error = null),
                  ),
                  if (_error case final error?) AuthErrorText(error),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.mlg,
                Spacing.sm,
                Spacing.mlg,
                Spacing.md,
              ),
              child: Column(
                children: [
                  BakasButton(
                    label: l10n.deleteForever,
                    variant: BakasButtonVariant.destructive,
                    loading: _deleting,
                    onPressed: confirmed ? () => _delete(user.userId) : null,
                  ),
                  const SizedBox(height: Spacing.sm),
                  BakasButton(
                    label: l10n.deleteKeep,
                    variant: BakasButtonVariant.text,
                    onPressed: _deleting ? null : _leave,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The card listing what deleting removes, each line with a coral cross.
class _WhatHappens extends StatelessWidget {
  const _WhatHappens({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surfaceRaised,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: p.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: Spacing.xs,
        ),
        child: Column(
          children: [
            for (final (i, line) in lines.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: p.surface),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.smd),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: p.accentInk,
                      ),
                    ),
                    const SizedBox(width: Spacing.smd),
                    Expanded(
                      child: Text(
                        line,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Export my data first": the export, offered once more before deleting.
class _ExportFirst extends StatelessWidget {
  const _ExportFirst({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      container: true,
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: ControlSizes.medium),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.md,
                vertical: Spacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.deleteExportFirst,
                          style: textTheme.labelLarge!.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            fontVariations: const [FontVariation.weight(600)],
                            letterSpacing: 0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.deleteExportDetail,
                          style: textTheme.labelMedium!.copyWith(
                            color: p.inkBody,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Spacing.smd),
                  if (busy)
                    SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: p.ink,
                        semanticsLabel: l10n.exportPreparing,
                      ),
                    )
                  else
                    ExcludeSemantics(
                      child: Icon(
                        Icons.download_rounded,
                        size: 18,
                        color: p.ink,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
