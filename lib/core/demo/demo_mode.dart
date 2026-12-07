import 'package:flutter/foundation.dart';

/// Developer demo mode: no Supabase, no sign-in, sample data in memory.
///
/// On with `BAKAS_DEMO=true` in `.env` (`--dart-define-from-file=.env`).
/// Never on in release builds, whatever the flag says.
const bool kDemoMode = bool.fromEnvironment('BAKAS_DEMO') && !kReleaseMode;
