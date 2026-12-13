import 'dart:io';

import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/profile/data/data_export.dart';
import 'package:bakas/features/profile/presentation/export_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

/// Returns a zip path without touching Drift or the disk (the real export
/// has its own tests).
class _FakeExport extends Fake implements DataExport {
  bool fail = false;
  final List<(String, String)> builtFor = [];

  @override
  Future<File> build({
    required String userId,
    required String username,
  }) async {
    if (fail) throw const FileSystemException('disk full');
    builtFor.add((userId, username));
    return File('/tmp/bakas-export-2026-12-06.zip');
  }
}

void main() {
  late _FakeExport export;
  late List<String> shared;

  Future<void> open(WidgetTester tester, String location) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    export = _FakeExport();
    shared = [];
    final container = await pumpBakasApp(
      tester,
      overrides: [
        dataExportProvider.overrideWithValue(export),
        shareFileProvider.overrideWithValue(
          (file, {origin}) async => shared.add(file.path),
        ),
      ],
    );
    container.read(appRouterProvider).go(location);
    await tester.pumpAndSettle();
  }

  testWidgets('Settings exports and opens the share sheet', (tester) async {
    await open(tester, '/profile/settings');

    await tester.tap(find.text('Export my data'));
    await tester.pumpAndSettle();

    expect(export.builtFor, [('u1', 'sainty')]);
    expect(shared, ['/tmp/bakas-export-2026-12-06.zip']);
  });

  testWidgets('a failed export says so', (tester) async {
    await open(tester, '/profile/settings');
    export.fail = true;

    await tester.tap(find.text('Export my data'));
    await tester.pumpAndSettle();

    expect(shared, isEmpty);
    expect(find.text('Couldn’t export your data. Try again.'), findsOneWidget);
  });

  testWidgets('Delete account offers the export first', (tester) async {
    await open(tester, '/profile/settings/delete-account');

    expect(find.text('Photos, notes and check-ins as a .zip'), findsOneWidget);
    await tester.tap(find.text('Export my data first'));
    await tester.pumpAndSettle();

    expect(shared, ['/tmp/bakas-export-2026-12-06.zip']);
  });
}
