import 'package:bakas/core/sync/sync_controller.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "You're offline · Keep going. Your bakas are saved on this phone." and
/// how many check-ins wait to sync (prototype Offline). Shown on Home only
/// while the last sync found no connection; nothing is ever blocked.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(syncOfflineProvider)) return const SizedBox.shrink();
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final pending = ref.watch(pendingCheckInCountProvider).value ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.md,
        Spacing.smd,
        Spacing.md,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            container: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.ink,
                borderRadius: BorderRadius.circular(Radii.lg),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: Spacing.smd,
                ),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.wifi_off_rounded,
                        size: 20,
                        color: p.glow2,
                      ),
                    ),
                    const SizedBox(width: Spacing.smd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.offlineTitle,
                            style: textTheme.bodyMedium!.copyWith(
                              color: p.background,
                              fontWeight: FontWeight.w600,
                              fontVariations: const [
                                FontVariation.weight(600),
                              ],
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            l10n.offlineBody,
                            style: textTheme.labelMedium!.copyWith(
                              color: p.background.withValues(alpha: 0.8),
                              letterSpacing: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (pending > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, Spacing.sm, 6, 0),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      Icons.sync_rounded,
                      size: 16,
                      color: p.inkBody,
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  Expanded(
                    child: _PendingLine(count: pending),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "**2** bakas waiting to sync", the number in mono.
class _PendingLine extends StatelessWidget {
  const _PendingLine({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = Theme.of(
      context,
    ).textTheme.labelMedium!.copyWith(color: p.inkBody, letterSpacing: 0);
    final text = context.l10n.offlinePending(count);
    final number = '$count';
    final at = text.indexOf(number);
    return Text.rich(
      TextSpan(
        style: style,
        children: at < 0
            ? [TextSpan(text: text)]
            : [
                TextSpan(text: text.substring(0, at)),
                TextSpan(
                  text: number,
                  style: style.mono.copyWith(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(text: text.substring(at + number.length)),
              ],
      ),
    );
  }
}
