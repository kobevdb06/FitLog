import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/one_rm.dart';
import '../../../core/calc/rpe.dart';
import '../../../core/calc/units.dart';
import '../../../core/calc/volume.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/db/models.dart';
import '../../../core/util/paths.dart';
import '../../chat/data/ai_client.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../../core/photos/photo_store.dart';
import '../../../core/photos/picked_copy.dart';
import '../../../core/photos/pick_recovery.dart';

part 'exercise_providers.g.dart';

const _uuid = Uuid();

/// The filter the exercise list is showing. Lives above the list so the search
/// field and the chips stay in sync.
@riverpod
class ExerciseFilterController extends _$ExerciseFilterController {
  @override
  ExerciseFilter build() => const ExerciseFilter();

  void setQuery(String query) => state = state.copyWith(query: query);

  void toggleMuscle(String muscle) {
    final next = Set<String>.from(state.muscles);
    next.contains(muscle) ? next.remove(muscle) : next.add(muscle);
    state = state.copyWith(muscles: next);
  }

  void toggleEquipment(String equipment) {
    final next = Set<String>.from(state.equipment);
    next.contains(equipment) ? next.remove(equipment) : next.add(equipment);
    state = state.copyWith(equipment: next);
  }

  void toggleCategory(String category) {
    final next = Set<String>.from(state.categories);
    next.contains(category) ? next.remove(category) : next.add(category);
    state = state.copyWith(categories: next);
  }

  /// A category of the user's own is matched on its own name, not on the
  /// built-in category underneath it: picking "Slee" should not drag in every
  /// other exercise that happens to be logged the same way.
  void toggleCustomCategory(String name) {
    final next = Set<String>.from(state.customCategories);
    next.contains(name) ? next.remove(name) : next.add(name);
    state = state.copyWith(customCategories: next);
  }

  void setCustomOnly(bool value) => state = state.copyWith(customOnly: value);

  void setFavouritesOnly(bool value) =>
      state = state.copyWith(favouritesOnly: value);

  void clear() => state = const ExerciseFilter();
}

@riverpod
Stream<List<ExerciseRow>> filteredExercises(Ref ref) {
  final filter = ref.watch(exerciseFilterControllerProvider);
  return ref.watch(databaseProvider).exercisesDao.watchExercises(filter);
}

@riverpod
Stream<ExerciseRow?> exerciseById(Ref ref, String id) =>
    ref.watch(databaseProvider).exercisesDao.watchById(id);

/// Whether any exercise carries a star, which is when the filter for them
/// earns its place among the others.
@riverpod
Stream<bool> hasFavouriteExercises(Ref ref) =>
    ref.watch(databaseProvider).exercisesDao.watchHasFavourites();

/// Watched rather than read once: adding a muscle group from the picker has to
/// show up in the list you are looking at.
@riverpod
Stream<List<String>> muscleOptions(Ref ref) =>
    ref.watch(databaseProvider).exercisesDao.watchPrimaryMuscles();

@riverpod
Stream<List<String>> equipmentOptions(Ref ref) =>
    ref.watch(databaseProvider).exercisesDao.watchEquipment();

/// Only the ones you added yourself, for the screen that manages them.
@riverpod
Stream<List<CustomMuscleRow>> customMuscles(Ref ref) =>
    ref.watch(databaseProvider).exercisesDao.watchCustomMuscles();

@riverpod
Stream<List<CustomEquipmentRow>> customEquipment(Ref ref) =>
    ref.watch(databaseProvider).exercisesDao.watchCustomEquipment();

@riverpod
Stream<List<CustomCategoryRow>> customCategories(Ref ref) =>
    ref.watch(databaseProvider).exercisesDao.watchCustomCategories();

/// The categories you can pick from: the built-in eight plus your own.
@riverpod
Stream<List<CategoryChoice>> categoryOptions(Ref ref) => ref
    .watch(databaseProvider)
    .exercisesDao
    .watchCustomCategories()
    .map(
      (rows) => [
        for (final category in ExerciseCategory.values)
          CategoryChoice(category),
        for (final row in rows) CategoryChoice.of(row.base, row.name),
      ],
    );

/// The exercises used most recently, shown at the top of the picker.
@riverpod
Future<List<ExerciseRow>> recentExercises(Ref ref) async {
  final dao = ref.watch(databaseProvider).exercisesDao;
  final ids = await dao.recentExerciseIds();
  if (ids.isEmpty) return const [];
  final rows = await dao.getByIds(ids);
  final byId = {for (final r in rows) r.id: r};
  return [
    for (final id in ids)
      if (byId[id] != null && !byId[id]!.isArchived) byId[id]!,
  ];
}

@riverpod
Future<List<ExerciseSession>> exerciseSessions(Ref ref, String exerciseId) =>
    ref.watch(databaseProvider).workoutsDao.exerciseSessions(exerciseId);

@riverpod
Stream<List<PersonalRecordRow>> exerciseRecords(Ref ref, String exerciseId) =>
    ref.watch(databaseProvider).recordsDao.watchRecordsForExercise(exerciseId);

@riverpod
Future<int> exerciseUsageCount(Ref ref, String exerciseId) =>
    ref.watch(databaseProvider).exercisesDao.timesUsed(exerciseId);

/// Which line the exercise chart is drawing.
enum ExerciseMetric {
  oneRm('Geschatte 1RM'),
  volume('Volume per sessie'),
  bestSet('Beste set'),
  totalReps('Totale reps'),

  /// The longest single hold of the session.
  longestHold('Langste tijd'),

  /// The furthest covered in one set.
  furthest('Verste afstand'),

  /// Everything covered in the session together.
  totalDistance('Totale afstand'),

  /// A maximum read off how hard the sets felt, rather than assumed from the
  /// reps alone. Offered only where there is an RPE to read it from.
  rpeOneRm('1RM via RPE');

  const ExerciseMetric(this.label);

  final String label;

  /// [label] on an exercise of [category]: the maximum of a pull-up has your
  /// body in it.
  String labelFor(ExerciseCategory category) =>
      this == oneRm && category == ExerciseCategory.bodyweight
      ? 'Geschatte 1RM met je lichaam'
      : label;

  /// The metrics worth offering for [category].
  ///
  /// A plank has no one-rep max and a run has no volume in kilograms; showing
  /// those would be four empty charts and no way to tell whether that means
  /// "no data" or "not a thing".
  /// The lines worth offering for this exercise *and* this history.
  ///
  /// [forCategory] answers from the exercise alone; the RPE line needs more
  /// than that, because it depends on whether anything has been scored. An
  /// empty chart cannot say whether that means "not yet" or "not a thing".
  static List<ExerciseMetric> forSessions(
    ExerciseCategory category,
    Iterable<ExerciseSession> sessions,
  ) {
    final base = forCategory(category);
    // Only where a weight on a bar means something: a plank has no maximum,
    // and body-weight work has no absolute load to read a percentage off.
    if (!category.hasWeight || !category.hasReps) return base;

    final scored = sessions.any(
      (session) => session.sets.any(
        (s) =>
            s.isCompleted &&
            s.side == null &&
            e1RmFromRpe(weightKg: s.weightKg, reps: s.reps, rpe: s.rpe) != null,
      ),
    );
    return scored ? [...base, rpeOneRm] : base;
  }

  static List<ExerciseMetric> forCategory(ExerciseCategory category) {
    if (category.hasDistance) {
      return const [furthest, totalDistance, longestHold];
    }
    if (category.hasDuration) return const [longestHold];
    return const [oneRm, volume, bestSet, totalReps];
  }
}

/// How a value on the chart of [metric] reads.
///
/// One place, because two screens draw the same chart and a number that reads
/// as kilograms under one and as seconds under the other would be worse than
/// either.
String formatExerciseMetric(
  ExerciseMetric metric,
  double value,
  Formatters formatters, {
  bool withUnit = false,
}) => switch (metric) {
  ExerciseMetric.totalReps =>
    withUnit ? '${value.round()} reps' : '${value.round()}',
  ExerciseMetric.volume => formatters.volume(value),
  ExerciseMetric.longestHold => Formatters.duration(value.round()),
  ExerciseMetric.furthest ||
  ExerciseMetric.totalDistance => formatters.distance(value),
  // An estimate is not precise to the quarter of a kilo.
  ExerciseMetric.oneRm ||
  ExerciseMetric.rpeOneRm when withUnit => formatters.estimate(value),
  ExerciseMetric.oneRm ||
  ExerciseMetric.rpeOneRm => formatters.weightValue(roundToStep(value, 0.25)),
  ExerciseMetric.bestSet =>
    withUnit ? formatters.weight(value) : formatters.weightValue(value),
};

/// The time span of the exercise chart.
enum ChartRange {
  month('1 maand', Duration(days: 31)),
  quarter('3 maanden', Duration(days: 92)),
  year('1 jaar', Duration(days: 366)),
  all('Alles', null);

  const ChartRange(this.label, this.window);

  final String label;
  final Duration? window;
}

/// Turns the sessions of one exercise into chart points.
///
/// [bodyLoadKg] is what of your body goes up with a bodyweight movement: the
/// estimated maximum counts it in, as Voortgang does (DECISIONS 368).
List<ChartPoint> buildExerciseSeries({
  required List<ExerciseSession> sessions,
  required ExerciseMetric metric,
  required ChartRange range,
  double bodyLoadKg = 0,
  DateTime? now,
}) {
  final cutoff = range.window == null
      ? null
      : (now ?? DateTime.now()).subtract(range.window!);

  final points = <ChartPoint>[];
  for (final session in sessions) {
    if (cutoff != null && session.date.isBefore(cutoff)) continue;

    final working = session.sets
        .where(
          (s) =>
              s.isCompleted && SetType.fromWire(s.setType).countsTowardsVolume,
        )
        .toList();
    if (working.isEmpty) continue;

    double? value;
    switch (metric) {
      case ExerciseMetric.oneRm:
        for (final s in working) {
          final estimate = reliableOneRm(
            weightKg: bodyLoadKg > 0
                ? (s.weightKg ?? 0) + bodyLoadKg
                : s.weightKg,
            reps: s.reps,
          );
          if (estimate != null && (value == null || estimate > value)) {
            value = estimate;
          }
        }
      case ExerciseMetric.volume:
        value = working.fold<double>(
          0,
          (sum, s) => sum + setVolumeKg(weightKg: s.weightKg, reps: s.reps),
        );
      case ExerciseMetric.bestSet:
        for (final s in working) {
          final w = s.weightKg;
          if (w != null && (value == null || w > value)) value = w;
        }
      case ExerciseMetric.totalReps:
        value = working
            .fold<int>(0, (sum, s) => sum + (s.reps ?? 0))
            .toDouble();
      case ExerciseMetric.longestHold:
        for (final s in working) {
          final seconds = s.durationSeconds;
          if (seconds != null && (value == null || seconds > value)) {
            value = seconds.toDouble();
          }
        }
      case ExerciseMetric.furthest:
        for (final s in working) {
          final metres = s.distanceM;
          if (metres != null && (value == null || metres > value)) {
            value = metres;
          }
        }
      case ExerciseMetric.totalDistance:
        value = working.fold<double>(0, (sum, s) => sum + (s.distanceM ?? 0));
      case ExerciseMetric.rpeOneRm:
        // One arm at a time is left out for the same reason the records leave
        // it out: 15 kg in one hand is not a worse day than 30 in two, and
        // letting it in would halve the estimate.
        value = sessionE1Rm([
          for (final s in working)
            if (s.side == null)
              ScoredSet(weightKg: s.weightKg, reps: s.reps, rpe: s.rpe),
        ]);
    }

    if (value != null && value > 0) {
      points.add(ChartPoint(session.date, value));
    }
  }

  points.sort((a, b) => a.at.compareTo(b.at));
  return points;
}

/// Creating and editing exercises the user made themselves.
// Kept alive on purpose. These objects hold a `Ref` and every one of their
// callers uses them across an async gap: a confirmation dialog, the photo
// picker, the PR configuration screen. An auto-disposing provider is torn down
// while that gap is open, and the next call throws on a dead `Ref`.
@Riverpod(keepAlive: true)
ExerciseEditor exerciseEditor(Ref ref) => ExerciseEditor(ref);

class ExerciseEditor {
  const ExerciseEditor(this.ref);

  final Ref ref;

  Future<String> create({
    required String name,
    required String primaryMuscle,
    required List<String> secondaryMuscles,
    required CategoryChoice category,
    String? equipment,
    String? instructions,
    String? startImageFile,
    String? endImageFile,
    bool imagesGenerated = false,
  }) async {
    final id = _uuid.v4();
    await ref
        .read(databaseProvider)
        .exercisesDao
        .insertExercise(
          ExercisesTableCompanion.insert(
            id: id,
            name: name.trim(),
            primaryMuscle: primaryMuscle,
            secondaryMuscles: Value(jsonEncode(secondaryMuscles)),
            equipment: Value(equipment),
            category: category.base.wire,
            customCategory: Value(category.name),
            instructions: Value(
              instructions == null || instructions.trim().isEmpty
                  ? null
                  : instructions.trim(),
            ),
            startImageFile: Value(startImageFile),
            endImageFile: Value(endImageFile),
            imagesGenerated: Value(imagesGenerated),
            isCustom: const Value(true),
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ),
        );
    return id;
  }

  Future<void> update({
    required String id,
    required String name,
    required String primaryMuscle,
    required List<String> secondaryMuscles,
    required CategoryChoice category,
    String? equipment,
    String? instructions,
    String? startImageFile,
    String? endImageFile,
    bool imagesGenerated = false,
  }) {
    return ref
        .read(databaseProvider)
        .exercisesDao
        .updateExercise(
          id,
          ExercisesTableCompanion(
            name: Value(name.trim()),
            primaryMuscle: Value(primaryMuscle),
            secondaryMuscles: Value(jsonEncode(secondaryMuscles)),
            equipment: Value(equipment),
            category: Value(category.base.wire),
            customCategory: Value(category.name),
            instructions: Value(
              instructions == null || instructions.trim().isEmpty
                  ? null
                  : instructions.trim(),
            ),
            startImageFile: Value(startImageFile),
            endImageFile: Value(endImageFile),
            imagesGenerated: Value(imagesGenerated),
          ),
        );
  }

  /// The long edge a frame is kept at.
  ///
  /// A frame is never shown larger than the card on the detail screen, so it
  /// asks for a good deal less than a progress photo, which the user can open
  /// full screen.
  static const int frameLongEdge = 720;

  /// Picks one frame and copies it into the photo directory.
  ///
  /// Returns the stored file name, or null when the user backed out. The file
  /// exists from here on; if the editor is then abandoned without saving, the
  /// startup reconcile removes it as an orphan. That is deliberate - deleting
  /// on the way out would need the screen to survive being killed mid-pick,
  /// and the reconcile already handles exactly this case.
  /// [taken] is a photo from FitLog's own camera already (DECISIONS 341):
  /// then the picker is skipped.
  Future<String?> pickFrame({
    required ImageSource source,
    required String? exerciseId,
    required bool isStart,
    String? taken,
  }) async {
    final paths = await ref.read(appPathsProvider.future);
    final recovery = PickRecovery(db: ref.read(databaseProvider), paths: paths);
    await recovery.remember(
      PendingPick.exerciseFrame(exerciseId: exerciseId, isStart: isStart),
    );

    try {
      final path =
          taken ??
          (await ImagePicker().pickImage(source: source, maxWidth: 2400))?.path;
      if (path == null) return null;

      try {
        return await PhotoStore(paths)
            .import(File(path), maxLongEdge: frameLongEdge);
      } finally {
        await forgetPickedCopy(path);
      }
    } finally {
      await recovery.forget();
    }
  }

  /// Draws an illustration for an exercise and stores it like any other
  /// frame.
  ///
  /// Returns the file name, and never runs without a token of its own: the
  /// caller checks, and so does this - one tap here costs the user money.
  Future<String?> drawFrame({
    required String name,
    required bool start,
    String? equipment,
    String? prompt,
    int? seed,
  }) async {
    // Drawing is switched off for the app; a caller that still asks gets
    // nothing, the same as without a token.
    if (!ref.read(imageGenerationProvider)) return null;

    // Straight from the database, not from the settings stream: reading a
    // stream nobody is listening to answers "still loading", which here would
    // read as "no token" and quietly draw nothing.
    final settings = await ref.read(databaseProvider).settingsDao.getSettings();
    final stored = settings.imageApiKey;
    final key = stored == null || stored.isEmpty ? null : stored;
    if (key == null) return null;

    final provider = DrawingService.fromWire(settings.imageProvider);
    final account = settings.imageAccountId;
    if (provider.needsAccount && (account == null || account.isEmpty)) {
      return null;
    }

    // Whether the kit may be attempted is the user's call, and it applies to
    // the coach's own sentences too: the tail is where it is enforced.
    final withEquipment = settings.imageEquipment ?? true;

    final generator = ref.read(imageGeneratorFactoryProvider)(
      key,
      provider: provider,
      accountId: account,
    );
    try {
      final bytes = await generator.draw(
        prompt == null || prompt.trim().isEmpty
            ? ImageGenerator.promptFor(
                name: name,
                equipment: equipment,
                start: start,
                withEquipment: withEquipment,
              )
            : ImageGenerator.stylise(prompt, withEquipment: withEquipment),
        seed: seed,
      );
      final paths = await ref.read(appPathsProvider.future);
      return await PhotoStore(paths)
          .importBytes(bytes, maxLongEdge: frameLongEdge);
    } finally {
      generator.close();
    }
  }

  /// Stars or unstars an exercise - one from the catalogue as much as one
  /// you made yourself.
  Future<void> setFavourite(String id, {required bool favourite}) => ref
      .read(databaseProvider)
      .exercisesDao
      .setFavourite(id, favourite: favourite);

  /// The weight you work towards on an exercise; null takes it away.
  Future<void> setGoal(String id, double? kg) =>
      ref.read(databaseProvider).exercisesDao.setGoal(id, kg);

  /// Copies a photo the user sent the coach onto an exercise, as a frame of
  /// its own.
  ///
  /// A copy, not the same file: the conversation and the exercise each keep
  /// theirs, so deleting the one never takes the picture from the other.
  /// Null when the photo is no longer there.
  Future<String?> frameFromChat(String fileName) async {
    final paths = await ref.read(appPathsProvider.future);
    final store = PhotoStore(paths);
    final source = store.fileFor(fileName);
    if (!await source.exists()) return null;
    return store.import(source, maxLongEdge: frameLongEdge);
  }

  Future<void> discardFrame(String fileName) async {
    final paths = await ref.read(appPathsProvider.future);
    await PhotoStore(paths).deleteFile(fileName);
  }

  Future<AppPaths> paths() => ref.read(appPathsProvider.future);

  /// Removes a custom exercise, or archives it when it appears in history or
  /// in a routine.
  ///
  /// Deleting a logged exercise would cascade into personal records and leave
  /// holes in old workouts, so those are hidden instead. One that only a
  /// routine held was deleted, and the routine's reference stopped it with a
  /// crash (DECISIONS 283).
  Future<bool> removeOrArchive(String id) async {
    final dao = ref.read(databaseProvider).exercisesDao;
    final used = await dao.timesUsed(id);
    if (used == 0 && !await dao.inAnyRoutine(id)) {
      final row = await dao.getById(id);
      await dao.deleteExercise(id);
      for (final frame in [row?.startImageFile, row?.endImageFile]) {
        if (frame != null) await discardFrame(frame);
      }
      return true;
    }
    await dao.setArchived(id, archived: true);
    return false;
  }
}

/// Reads the JSON array of secondary muscles off a row.
List<String> decodeSecondaryMuscles(String raw) {
  try {
    return (jsonDecode(raw) as List).cast<String>();
  } on FormatException {
    return const [];
  }
}

/// The exercises the page about pulleys lists.
@riverpod
Stream<List<ExerciseRow>> exercisesWithPulley(Ref ref) =>
    ref.watch(databaseProvider).exercisesDao.watchWithPulley();

/// The machines of an exercise to choose from.
@riverpod
Stream<List<ExerciseMachineRow>> exerciseMachines(Ref ref, String exerciseId) =>
    ref.watch(databaseProvider).machinesDao.watchMachinesOf(exerciseId);

/// Every machine by id, those taken out of the choice among them: an old
/// session still names one.
@riverpod
Stream<Map<String, ExerciseMachineRow>> machinesById(Ref ref) =>
    ref.watch(databaseProvider).machinesDao.watchAll();
