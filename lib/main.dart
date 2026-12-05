import 'package:bakas/app.dart';
import 'package:bakas/core/supabase/supabase_config.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
