import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// Shows [builder]'s content in a Bakas bottom sheet over the scrim.
Future<T?> showBakasSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    backgroundColor: Colors.transparent,
    barrierColor: context.palette.scrim,
    elevation: 0,
    builder: (context) => BakasSheet(child: builder(context)),
  );
}

/// The sheet surface: 28 px top corners and a drag handle (ErrorState).
class BakasSheet extends StatelessWidget {
  const BakasSheet({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radii.sheet),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            20,
            10,
            20,
            Spacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: p.handle,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              // Lets scrollable content (e.g. the check-in sheet) shrink to
              // the screen instead of overflowing on small phones.
              Flexible(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
