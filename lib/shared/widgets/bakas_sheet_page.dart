import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/shared/widgets/bakas_sheet.dart';
import 'package:flutter/material.dart';

/// A go_router page that shows [child] in a [BakasSheet] over the current
/// screen (prototype: CheckIn, EditHabit, ErrorState are sheets).
class BakasSheetPage<T> extends Page<T> {
  const BakasSheetPage({required this.child, super.key, super.name});

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => ModalBottomSheetRoute<T>(
    settings: this,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    modalBarrierColor: context.palette.scrim,
    builder: (context) => Padding(
      // Rise above the keyboard while typing a note.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: BakasSheet(child: child),
    ),
  );
}
