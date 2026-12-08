import 'package:bakas/app.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/demo/demo_auth_repository.dart';
import 'package:bakas/core/demo/demo_mode.dart';
import 'package:bakas/core/demo/demo_seed.dart';
import 'package:bakas/core/supabase/supabase_config.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kDemoMode) {
    await _runDemo();
    return;
  }

  if (!SupabaseConfig.isConfigured) {
    throw StateError(
      'Supabase is not configured. Copy .env.example to .env, fill in the '
      'bakas-dev values and run: flutter run --dart-define-from-file=.env',
    );
  }

  // Restores the stored session from disk; it does not wait on the network.
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  runApp(const ProviderScope(child: BakasApp()));
}

/// Demo mode: signed in as the demo user, sample data in an in-memory
/// database that resets on every launch. No Supabase, no real data.
/// [kDemoFresh] starts at onboarding with an empty database instead.
Future<void> _runDemo() async {
  final db = AppDatabase(NativeDatabase.memory());
  if (!kDemoFresh) {
    await seedDemoData(db, today: LocalDate.today(), userId: demoUserId);
  }
  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          kDemoFresh ? DemoAuthRepository.fresh() : DemoAuthRepository(),
        ),
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: const BakasApp(),
    ),
  );
}
