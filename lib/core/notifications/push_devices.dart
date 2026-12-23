import 'package:bakas/core/demo/demo_mode.dart';
import 'package:bakas/core/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The server's list of phones to notify (migration `…_create_push`), each
/// known by its Firebase Installation ID (`fid`).
abstract interface class PushDevices {
  /// Puts this phone on the signed-in user's list, or updates it.
  Future<void> register({
    required String fid,
    required String language,
    required Duration utcOffset,
  });

  /// Takes this phone off the signed-in user's list.
  Future<void> remove(String fid);
}

/// [PushDevices] on Supabase.
class SupabasePushDevices implements PushDevices {
  SupabasePushDevices(this._client);

  final SupabaseClient _client;

  @override
  Future<void> register({
    required String fid,
    required String language,
    required Duration utcOffset,
  }) => _client.rpc<void>(
    'register_push_device',
    params: {
      'device_fid': fid,
      'device_language': language,
      'device_utc_offset_minutes': utcOffset.inMinutes,
    },
  );

  @override
  Future<void> remove(String fid) => _client.rpc<void>(
    'remove_push_device',
    params: {'device_fid': fid},
  );
}

/// The server's list of phones, or null in demo mode. Overridden in tests.
final Provider<PushDevices?> pushDevicesProvider = Provider<PushDevices?>(
  (ref) =>
      kDemoMode ? null : SupabasePushDevices(ref.watch(supabaseClientProvider)),
);
