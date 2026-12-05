import 'package:bakas/app.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';

/// Pumps [BakasApp] with a [FakeAuthRepository] instead of Supabase and a
/// fixed clock instead of the real time.
///
/// Returns the container so tests can read providers (e.g. the router).
Future<ProviderContainer> pumpBakasApp(
  WidgetTester tester, {
  AuthStatus status = signedInStatus,
  FakeAuthRepository? auth,
  Locale? locale,
  DateTime Function()? clock,
}) async {
  // A ProviderScope (not a container torn down later) is disposed with the
  // widget tree, so provider timers are cancelled before the test ends.
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          auth ?? FakeAuthRepository(status),
        ),
        // Midday by default, so tests get the day theme unless they ask.
        clockProvider.overrideWithValue(
          clock ?? () => DateTime(2026, 12, 6, 12),
        ),
      ],
      child: BakasApp(locale: locale),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(BakasApp)));
}
