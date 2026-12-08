import 'package:flutter/foundation.dart';

/// Developer demo mode: no Supabase, no sign-in, sample data in memory.
///
/// On with `BAKAS_DEMO=true` in `.env` (`--dart-define-from-file=.env`).
/// Never on in release builds, whatever the flag says.
const bool kDemoMode = bool.fromEnvironment('BAKAS_DEMO') && !kReleaseMode;

/// Demo mode as a brand-new user: starts at the Username step with an empty
/// database, to walk through onboarding. `BAKAS_DEMO_FRESH=true` in `.env`.
const bool kDemoFresh = kDemoMode && bool.fromEnvironment('BAKAS_DEMO_FRESH');
