import 'dart:async';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/media/voice_note.dart';
import 'package:bakas/core/media/voice_recorder.dart';
import 'package:bakas/core/media/voice_store.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/palette.dart';
import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/access_off_sheet.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/promises_card.dart';
import 'package:bakas/shared/widgets/voice_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

// Prototype VoiceRecord geometry.
const double _barsHeight = 80;
const double _barsWidth = 284;
const double _barWidth = 5;
const double _recordSize = 84;
const double _recordBorder = 4;
const double _recordDot = 60;
const double _stopSquare = 32;
const double _sideButton = 52;
const double _ringSpread = 22;
const Duration _ringDuration = Duration(milliseconds: 1400);
const Duration _morphDuration = Duration(milliseconds: 200);

/// Shorter than this is a slip of the finger, not a voice note.
const Duration _shortest = Duration(seconds: 1);

/// Whether the microphone was explained on this phone.
final StreamProvider<bool> _explainedProvider = StreamProvider.autoDispose(
  (ref) => ref
      .watch(appDatabaseProvider)
      .settingsDao
      .watchValue(SettingsKeys.voiceExplained)
      .map((value) => value == 'true'),
);

/// Records a voice note for the check-in sheet under it (v1 prototype
/// VoiceRecord). The first time, it explains the microphone before the
/// system prompt (§6.2, decided Dec 2026).
///
/// The prototype's live transcript waits for M6 (transcription).
class VoiceRecordScreen extends ConsumerWidget {
  const VoiceRecordScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(_explainedProvider).value) {
        null => const Scaffold(body: SizedBox.expand()),
        false => const _MicrophoneIntro(),
        true => const _Recorder(),
      };
}

/// "Record a voice note?" — what the microphone is for, in the layout of the
/// prototype's Permissions. Its one button leads to the system prompt.
class _MicrophoneIntro extends ConsumerStatefulWidget {
  const _MicrophoneIntro();

  @override
  ConsumerState<_MicrophoneIntro> createState() => _MicrophoneIntroState();
}

class _MicrophoneIntroState extends ConsumerState<_MicrophoneIntro> {
  bool _asking = false;

  Future<void> _continue() async {
    setState(() => _asking = true);
    final settings = ref.read(appDatabaseProvider).settingsDao;
    final recorder = ref.read(voiceRecorderProvider)();
    try {
      // Either answer goes on to the recorder; it says how to turn the
      // microphone on if it's off.
      await recorder.askPermission();
    } finally {
      unawaited(recorder.dispose());
      await settings.setValue(SettingsKeys.voiceExplained, 'true');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.md,
                  Spacing.xxl,
                  Spacing.md,
                  Spacing.md,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Spacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: EmphasizedText(
                            l10n.voiceIntroTitle,
                            emphasis: l10n.voiceIntroTitleEmphasis,
                            style: context.bakasText.screenTitle,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.voiceIntroBody,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium!.copyWith(color: p.inkBody),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Spacing.lg),
                  PromisesCard(
                    promises: [
                      (
                        icon: Icons.mic_none_rounded,
                        tile: p.accentSoft,
                        color: p.accentInk,
                        title: l10n.voicePromiseTapTitle,
                        body: l10n.voicePromiseTapBody,
                      ),
                      (
                        icon: Icons.lock_outline_rounded,
                        tile: p.surface,
                        color: p.ink,
                        title: l10n.voicePromisePrivateTitle,
                        body: l10n.voicePromisePrivateBody,
                      ),
                      (
                        icon: Icons.cloud_off_rounded,
                        tile: p.glow1,
                        color: p.glow4,
                        title: l10n.voicePromiseNoUploadTitle,
                        body: l10n.voicePromiseNoUploadBody,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.mlg,
                Spacing.sm,
                Spacing.mlg,
                Spacing.md,
              ),
              child: BakasButton(
                label: l10n.voiceIntroContinue,
                loading: _asking,
                onPressed: _asking ? null : _continue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Phase { ready, recording, recorded }

class _Recorder extends ConsumerStatefulWidget {
  const _Recorder();

  @override
  ConsumerState<_Recorder> createState() => _RecorderState();
}

class _RecorderState extends ConsumerState<_Recorder> {
  late final VoiceRecorder _recorder;
  late final AppLifecycleListener _lifecycle;
  final List<StreamSubscription<void>> _subscriptions = [];
  Timer? _ticker;

  _Phase _phase = _Phase.ready;

  /// Starting, stopping or saving; taps wait.
  bool _busy = false;
  bool _failed = false;

  /// The microphone is being turned on.
  bool _starting = false;

  VoiceStore? _store;

  /// The temporary file being recorded or recorded, until it's saved.
  String? _file;
  DateTime _startedAt = DateTime(0);
  Duration _elapsed = Duration.zero;
  final List<double> _levels = [];

  @override
  void initState() {
    super.initState();
    _recorder = ref.read(voiceRecorderProvider)();
    // Never record in the background.
    _lifecycle = AppLifecycleListener(onHide: () => unawaited(_stop()));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _lifecycle.dispose();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_cleanUp(recording: _starting || _phase == _Phase.recording));
    super.dispose();
  }

  /// Leaves nothing behind: the microphone off, an unsaved file deleted.
  Future<void> _cleanUp({required bool recording}) async {
    final file = _file;
    if (recording) await _recorder.cancel();
    await _recorder.dispose();
    if (file != null) await _store?.discard(file);
  }

  /// Follows the recorder, from its first recording on.
  void _listen() {
    if (_subscriptions.isNotEmpty) return;
    _subscriptions
      ..add(
        _recorder.levels.listen((level) {
          if (_phase == _Phase.recording) setState(() => _levels.add(level));
        }),
      )
      // A call took the microphone: keep what there is.
      ..add(_recorder.interruptions.listen((_) => unawaited(_stop())));
  }

  /// Runs [action] unless another is still going, showing "Couldn't record"
  /// and going back to [onFail] if it fails.
  Future<void> _guard(
    Future<void> Function() action, {
    _Phase onFail = _Phase.ready,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await action();
    } on Object {
      if (mounted) {
        _ticker?.cancel();
        setState(() {
          _failed = true;
          _phase = onFail;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Starts a recording, replacing any there is.
  Future<void> _record() => _guard(() async {
    final l10n = context.l10n;
    if (!await _recorder.askPermission()) {
      if (mounted) {
        await showAccessOffSheet(
          context: context,
          title: l10n.micDeniedTitle,
          body: l10n.micDeniedBody,
        );
      }
      return;
    }
    final store = await ref.read(voiceStoreProvider.future);
    _store = store;
    if (_phase == _Phase.recording) await _recorder.cancel();
    await _discardFile();
    if (!mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    final file = _file = store.newRecordingPath();
    _starting = true;
    try {
      await _recorder.start(file);
    } finally {
      _starting = false;
    }
    if (!mounted) return;
    _listen();
    _startedAt = ref.read(clockProvider)();
    _ticker?.cancel();
    _ticker = Timer.periodic(voiceLevelInterval, (_) => _tick());
    setState(() {
      _phase = _Phase.recording;
      _elapsed = Duration.zero;
      _levels.clear();
    });
  });

  void _tick() {
    final elapsed = ref.read(clockProvider)().difference(_startedAt);
    setState(
      () => _elapsed = elapsed > maxVoiceLength ? maxVoiceLength : elapsed,
    );
    if (elapsed >= maxVoiceLength) unawaited(_stop());
  }

  Future<void> _stop() async {
    if (_phase != _Phase.recording) return;
    await _guard(() async {
      _ticker?.cancel();
      await _recorder.stop();
      if (!mounted) return;
      unawaited(HapticFeedback.mediumImpact());
      if (_elapsed < _shortest) {
        await _discardFile();
        if (!mounted) return;
        setState(() {
          _phase = _Phase.ready;
          _elapsed = Duration.zero;
          _levels.clear();
        });
      } else {
        setState(() => _phase = _Phase.recorded);
      }
    });
  }

  Future<void> _save() => _guard(() async {
    await ref
        .read(voiceDraftProvider.notifier)
        .keep(_file!, length: _elapsed, levels: waveform(_levels));
    _file = null;
    if (mounted) _leave();
  }, onFail: _Phase.recorded);

  Future<void> _discardFile() async {
    final file = _file;
    _file = null;
    if (file != null) await _store?.discard(file);
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.goNamed(AppRoute.checkIn.name);

  @override
  Widget build(BuildContext context) {
    // Keeps the sheet's draft alive while this is on top of it.
    ref.watch(voiceDraftProvider);
    return Theme(
      data: AppTheme.night,
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          final p = context.palette;
          final textTheme = Theme.of(context).textTheme;
          final recording = _phase == _Phase.recording;
          return SystemBars(
            child: Scaffold(
              backgroundColor: p.background,
              body: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Spacing.md,
                        Spacing.sm,
                        Spacing.md,
                        0,
                      ),
                      child: Row(
                        children: [
                          BakasIconButton(
                            icon: Icons.close_rounded,
                            semanticLabel: l10n.voiceCancel,
                            onPressed: _leave,
                          ),
                          const SizedBox(width: Spacing.sm),
                          Expanded(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 14,
                                  color: p.inkBody,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    l10n.voicePrivate,
                                    style: textTheme.labelMedium!.copyWith(
                                      color: p.inkBody,
                                      letterSpacing: 0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Balances the close button.
                          const SizedBox(
                            width: ControlSizes.touch + Spacing.sm,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Spacing.lg,
                          ),
                          child: Column(
                            children: [
                              Text(
                                formatVoiceLength(_elapsed),
                                style: context.bakasText.recorderTime,
                              ),
                              const SizedBox(height: 28),
                              SizedBox(
                                width: _barsWidth,
                                child: _bars(p),
                              ),
                              if (_failed) ...[
                                const SizedBox(height: 28),
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    l10n.voiceFailed,
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodyMedium!.copyWith(
                                      color: p.accentInk,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Spacing.lg,
                        Spacing.sm,
                        Spacing.lg,
                        Spacing.lg,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _SideButton(
                            label: l10n.voiceRestart,
                            onPressed: _phase == _Phase.ready ? null : _record,
                            child: Icon(
                              Icons.replay_rounded,
                              size: 20,
                              color: p.ink,
                            ),
                          ),
                          _RecordButton(
                            recording: recording,
                            label: switch (_phase) {
                              _Phase.ready => l10n.voiceStart,
                              _Phase.recording => l10n.voiceStop,
                              _Phase.recorded => l10n.voiceAgain,
                            },
                            onPressed: recording ? _stop : _record,
                          ),
                          _SaveButton(
                            onPressed: _phase == _Phase.recorded ? _save : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// While recording, the latest sound scrolls in from the left; once
  /// recorded, the whole note.
  Widget _bars(BakasPalette p) {
    final List<double> levels;
    if (_phase == _Phase.recorded) {
      levels = [
        for (final level in waveform(_levels)) level / maxVoiceLevel,
      ];
    } else {
      final from = _levels.length - voiceBarCount;
      levels = from > 0 ? _levels.sublist(from) : List.of(_levels);
    }
    return VoiceBars(
      levels: levels,
      filled: levels.length / voiceBarCount,
      height: _barsHeight,
      barWidth: _barWidth,
      color: p.accent,
      dimColor: p.inkTertiary,
    );
  }
}

/// The round record button: a dot to start, a square to stop, with a ring
/// pulsing out while recording (still with Reduce Motion).
class _RecordButton extends StatefulWidget {
  const _RecordButton({
    required this.recording,
    required this.label,
    required this.onPressed,
  });

  final bool recording;
  final String label;
  final VoidCallback onPressed;

  @override
  State<_RecordButton> createState() => _RecordButtonState();
}

class _RecordButtonState extends State<_RecordButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: _ringDuration,
  );

  void _sync() {
    if (widget.recording && !MediaQuery.disableAnimationsOf(context)) {
      if (!_ring.isAnimating) unawaited(_ring.repeat());
    } else {
      _ring.reset();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_RecordButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = widget.recording ? _stopSquare : _recordDot;
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      child: AnimatedBuilder(
        animation: _ring,
        builder: (context, child) {
          final t = Curves.easeOut.transform(_ring.value);
          return DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                if (_ring.isAnimating)
                  BoxShadow(
                    color: p.accent.withValues(alpha: 0.5 * (1 - t)),
                    spreadRadius: _ringSpread * t,
                  ),
              ],
            ),
            child: child,
          );
        },
        child: Material(
          color: p.background,
          shape: CircleBorder(
            side: BorderSide(color: p.ink, width: _recordBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onPressed,
            child: SizedBox.square(
              dimension: _recordSize,
              child: Center(
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : _morphDuration,
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(
                      widget.recording ? Radii.md : _recordDot / 2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round button beside the record button.
class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.label,
    required this.onPressed,
    required this.child,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget child;

  /// The surface color unless set.
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onPressed != null,
    label: label,
    excludeSemantics: true,
    onTap: onPressed,
    child: Material(
      color: color ?? context.palette.surface,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox.square(
          dimension: _sideButton,
          child: Center(child: child),
        ),
      ),
    ),
  );
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final enabled = onPressed != null;
    return _SideButton(
      label: l10n.voiceSave,
      onPressed: onPressed,
      color: enabled ? p.ink : p.surface,
      child: Padding(
        padding: const EdgeInsets.all(6),
        // A fixed circle: large text shrinks to fit it.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            l10n.voiceSave,
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
              fontWeight: FontWeight.w700,
              fontVariations: const [FontVariation.weight(700)],
              letterSpacing: 0,
              color: enabled ? p.background : p.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
