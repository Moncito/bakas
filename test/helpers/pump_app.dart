import 'package:bakas/app.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';

/// Pumps [BakasApp] with a [FakeAuthRepository] instead of Supabase.
///
/// Returns the container so tests can read providers (e.g. the router).
Future<ProviderContainer> pumpBakasApp(
  WidgetTester tester, {
  AuthStatus status = signedInStatus,
  FakeAuthRepository? auth,
  Locale? locale,
}) async {
  final container = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(
        auth ?? FakeAuthRepository(status),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: BakasApp(locale: locale),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}
