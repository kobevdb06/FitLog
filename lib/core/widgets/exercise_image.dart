import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../db/database.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../util/paths.dart';
import 'appear.dart';
import 'common.dart';
import 'exercise_figure.dart';
import 'photo_image.dart';

/// Where `tool/build_exercise_images.dart` writes its output.
const String kExerciseAssetDir = 'assets/exercises';
const String kExerciseManifestAsset = '$kExerciseAssetDir/manifest.json';

/// Which exercises have a bundled illustration, and in what shape.
///
/// The tool writes this alongside the images so neither the app nor the tests
/// have to guess a file name and hope: an id that is not listed here has no
/// asset on purpose, and the UI falls back to the muscle icon.
class ExerciseImageManifest {
  const ExerciseImageManifest({
    required this.format,
    required this.animated,
    required this.staticOnly,
    required this.withoutImages,
  });

  const ExerciseImageManifest.empty()
    : format = 'webp',
      animated = const {},
      staticOnly = const {},
      withoutImages = const {};

  /// `webp` or, when libwebp was unavailable at build time, `gif`.
  final String format;

  /// Ids with a two-frame looping animation.
  final Set<String> animated;

  /// Ids with a single still frame.
  final Set<String> staticOnly;

  /// Ids the source dataset has no picture for.
  final Set<String> withoutImages;

  bool hasImage(String id) => animated.contains(id) || staticOnly.contains(id);

  bool isAnimated(String id) => animated.contains(id);

  String assetFor(String id) => '$kExerciseAssetDir/$id.$format';

  String thumbFor(String id) => '$kExerciseAssetDir/${id}_thumb.$format';

  static ExerciseImageManifest parse(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    Set<String> read(String key) =>
        ((json[key] as List?) ?? const []).cast<String>().toSet();

    return ExerciseImageManifest(
      format: json['format'] as String? ?? 'webp',
      animated: read('animated'),
      staticOnly: read('static_only'),
      withoutImages: read('without_images'),
    );
  }

  /// Returns an empty manifest when the assets were never generated, so a
  /// checkout without them still runs.
  static Future<ExerciseImageManifest> load() async {
    try {
      return parse(await rootBundle.loadString(kExerciseManifestAsset));
    } on Object {
      return const ExerciseImageManifest.empty();
    }
  }
}

/// The frame files a user-made exercise points at, in order.
///
/// The bundled catalogue draws from the asset manifest; an exercise the user
/// made has no assets and carries its own pictures instead. Everything below
/// checks for those first, so a picture the user added always wins over the
/// fallback badge.
List<File> exerciseFrames(ExerciseRow exercise, AppPaths? paths) {
  if (paths == null) return const [];
  return [
    for (final name in [exercise.startImageFile, exercise.endImageFile])
      if (name != null) paths.photoFile(name),
  ];
}

/// The small still image used in lists and search results.
///
/// Never animated: decoding dozens of animations while scrolling is what makes
/// a list stutter.
/// What an exercise's picture flies as, from the library to its page
/// (DECISIONS 311).
String exerciseHeroTag(String exerciseId) => 'exercise-image-$exerciseId';

/// Whether [exercise] has a picture, decided the way [ExerciseThumb] and
/// [ExerciseAnimation] decide it: frames the user made, a movement, or a
/// bundled one.
bool hasExerciseImage(
  ExerciseRow exercise,
  ExerciseImageManifest? manifest,
  AppPaths? paths,
) =>
    exerciseFrames(exercise, paths).isNotEmpty ||
    exerciseMovement(exercise) != null ||
    (!exercise.isCustom && manifest != null && manifest.hasImage(exercise.id));

class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb({
    super.key,
    required this.exercise,
    required this.manifest,
    this.paths,
    this.size = 44,
  });

  final ExerciseRow exercise;
  final ExerciseImageManifest? manifest;

  /// Needed only to resolve the frames of a user-made exercise.
  final AppPaths? paths;

  final double size;

  @override
  Widget build(BuildContext context) {
    final manifest = this.manifest;
    final fallback = MuscleAvatar(muscle: exercise.primaryMuscle, size: size);
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);

    final frames = exerciseFrames(exercise, paths);
    if (frames.isNotEmpty) {
      // The start position, never the loop: a list that animates its rows is
      // unreadable while it scrolls.
      return ClipRRect(
        borderRadius: BorderRadius.circular(size / 4),
        child: photoImage(
          frames.first,
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: (size * devicePixelRatio).round(),
          gaplessPlayback: true,
          errorBuilder: (context, error, stack) => fallback,
        ),
      );
    }

    final movement = exerciseMovement(exercise);
    final String asset;
    if (movement != null) {
      asset = figureThumb(movement, Theme.of(context).brightness);
    } else if (!exercise.isCustom &&
        manifest != null &&
        manifest.hasImage(exercise.id)) {
      asset = manifest.thumbFor(exercise.id);
    } else {
      return fallback;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 4),
      child: Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        // Decoding at display size instead of full asset size.
        cacheWidth: (size * devicePixelRatio).round(),
        gaplessPlayback: true,
        frameBuilder: pictureIn,
        errorBuilder: (context, error, stack) => fallback,
      ),
    );
  }
}

/// How an exercise is done, on its own page and in the quick look.
///
/// Three sources feed it. An exercise with a movement shows the 3D figure
/// ([ExerciseFigure]), with its photos to fall back on. The others in the
/// catalogue have a bundled animation of two photos, which Flutter decodes
/// and loops itself. An exercise the user made has two plain JPEGs instead,
/// so the loop is driven here - same 700ms beat, so the two look alike side
/// by side.
///
/// Tapping pauses any of them on the frame that is showing, because a loop
/// is distracting while you are reading the instructions underneath.
class ExerciseAnimation extends StatefulWidget {
  const ExerciseAnimation({
    super.key,
    required this.exercise,
    required this.manifest,
    this.paths,
    this.height,
  });

  final ExerciseRow exercise;
  final ExerciseImageManifest? manifest;

  /// Needed only to resolve the frames of a user-made exercise.
  final AppPaths? paths;

  /// How high it is; four wide and three high without it.
  final double? height;

  /// How long one frame is held. The bundled animations are built at this
  /// interval, so the two kinds run at the same speed.
  static const Duration frameDuration = Duration(milliseconds: 700);

  @override
  State<ExerciseAnimation> createState() => _ExerciseAnimationState();
}

class _ExerciseAnimationState extends State<ExerciseAnimation> {
  bool _paused = false;
  int _frame = 0;

  /// This phone could not draw the figure: the photos it is.
  bool _figureFailed = false;
  Timer? _timer;

  List<File> get _frames => exerciseFrames(widget.exercise, widget.paths);

  /// Whether Android's wish for less motion has been looked at yet.
  bool _motionChecked = false;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // With less motion asked for it starts still; a tap plays it
    // (DECISIONS 311). Only at the start: a tap later is the user's.
    if (!_motionChecked) {
      _motionChecked = true;
      if (AppMotion.reduced(context)) {
        _paused = true;
        _syncTimer();
      }
    }
  }

  @override
  void didUpdateWidget(ExerciseAnimation old) {
    super.didUpdateWidget(old);
    if (old.exercise.id != widget.exercise.id) _figureFailed = false;
    _syncTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// The timer only runs while there are two frames to alternate and the user
  /// has not paused it; a single frame is a still picture, not a loop.
  void _syncTimer() {
    final shouldRun = !_paused && _frames.length == 2;
    if (shouldRun && _timer == null) {
      _timer = Timer.periodic(ExerciseAnimation.frameDuration, (_) {
        if (mounted) setState(() => _frame = 1 - _frame);
      });
    } else if (!shouldRun) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    _syncTimer();
  }

  @override
  Widget build(BuildContext context) {
    final frames = _frames;
    if (frames.isNotEmpty) return _buildOwnFrames(frames);

    final movement = exerciseMovement(widget.exercise);
    if (movement != null && !_figureFailed) {
      return _Frame(
        label: widget.exercise.name,
        height: widget.height,
        paused: _paused,
        onTap: _togglePause,
        // The figure brings its own background: that of a card.
        card: true,
        child: ExerciseFigure(
          key: ValueKey(movement),
          movement: movement,
          playing: !_paused,
          onFailed: () => setState(() => _figureFailed = true),
        ),
      );
    }

    final manifest = widget.manifest;
    if (widget.exercise.isCustom ||
        manifest == null ||
        !manifest.hasImage(widget.exercise.id)) {
      return _Fallback(exercise: widget.exercise, height: widget.height);
    }
    return _buildBundled(manifest);
  }

  Widget _buildOwnFrames(List<File> frames) {
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final animated = frames.length == 2;

    return _Frame(
      label: widget.exercise.name,
      height: widget.height,
      paused: _paused,
      onTap: animated ? _togglePause : null,
      // Both frames stay built, so switching between them is a repaint rather
      // than a decode. Decoding on the beat would show as a stutter.
      child: IndexedStack(
        index: animated ? _frame : 0,
        alignment: Alignment.center,
        sizing: StackFit.expand,
        children: [
          for (final file in frames)
            photoImage(
              file,
              fit: BoxFit.contain,
              cacheWidth: (360 * devicePixelRatio).round(),
              gaplessPlayback: true,
              errorBuilder: (context, error, stack) =>
                  _Fallback(exercise: widget.exercise, height: widget.height),
            ),
        ],
      ),
    );
  }

  Widget _buildBundled(ExerciseImageManifest manifest) {
    final animated = manifest.isAnimated(widget.exercise.id);
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);

    return _Frame(
      label: widget.exercise.name,
      height: widget.height,
      paused: _paused,
      onTap: animated ? _togglePause : null,
      // Flutter pauses a multi-frame image when TickerMode is off, which is
      // exactly what tap-to-pause needs.
      child: TickerMode(
        enabled: !_paused,
        child: Image.asset(
          manifest.assetFor(widget.exercise.id),
          fit: BoxFit.contain,
          cacheWidth: (360 * devicePixelRatio).round(),
          gaplessPlayback: true,
          frameBuilder: pictureIn,
          errorBuilder: (context, error, stack) =>
              _Fallback(exercise: widget.exercise, height: widget.height),
        ),
      ),
    );
  }
}

/// The box a picture stands in: as high as asked, or four wide and three
/// high.
class _Box extends StatelessWidget {
  const _Box({required this.height, required this.child});

  final double? height;
  final Widget child;

  @override
  Widget build(BuildContext context) => height == null
      ? AspectRatio(aspectRatio: 4 / 3, child: child)
      : SizedBox(height: height, width: double.infinity, child: child);
}

/// The card the illustration sits in, with the button to play it on over it
/// once it is paused.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.label,
    required this.height,
    required this.paused,
    required this.onTap,
    required this.child,
    this.card = false,
  });

  final String label;
  final double? height;
  final bool paused;

  /// Holds it still or plays it on; null when it is a still picture.
  final VoidCallback? onTap;

  /// Whether it stands on the colour of a card, with a card's shadow.
  final bool card;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final corners = BorderRadius.circular(AppSpacing.radiusLg);
    final moves = onTap != null;
    return Semantics(
      label: 'Zo doe je een $label',
      value: moves && paused ? 'Gepauzeerd' : null,
      onTapHint: !moves
          ? null
          : paused
          ? 'afspelen'
          : 'pauzeren',
      child: GestureDetector(
        onTap: onTap,
        child: _Box(
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: card ? colors.surface : colors.surfaceContainerHighest,
              borderRadius: corners,
              boxShadow: card ? AppColors.cardShadowOf(context) : null,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(borderRadius: corners, child: child),
                if (moves && paused)
                  const Positioned(
                    right: AppSpacing.md,
                    bottom: AppSpacing.md,
                    child: PlayButton(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows that a picture is paused, and where to play it on. The whole
/// picture takes the tap.
class PlayButton extends StatelessWidget {
  const PlayButton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: AppSpacing.minTouch,
      height: AppSpacing.minTouch,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: theme.colorScheme.onSurface,
      ),
      child: Icon(
        Icons.play_arrow_rounded,
        color: theme.scaffoldBackgroundColor,
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({required this.exercise, required this.height});

  final ExerciseRow exercise;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return _Box(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
        child: Center(
          child: MuscleAvatar(muscle: exercise.primaryMuscle, size: 80),
        ),
      ),
    );
  }
}
