/// String-backed enums used by the database. The wire values are English and
/// stable; the labels are Dutch and only ever used for display.
library;

enum ExerciseCategory {
  barbell('barbell', 'Halterstang', hasWeight: true),
  dumbbell('dumbbell', 'Dumbbells', hasWeight: true),
  machine('machine', 'Machine', hasWeight: true),
  cable('cable', 'Kabel', hasWeight: true),
  bodyweight('bodyweight', 'Eigen gewicht', hasWeight: false),
  assistedBodyweight('assisted_bodyweight', 'Geassisteerd', hasWeight: true),
  duration('duration', 'Op tijd', hasWeight: false, hasDuration: true),
  cardio(
    'cardio',
    'Cardio',
    hasWeight: false,
    hasDuration: true,
    hasDistance: true,
  );

  const ExerciseCategory(
    this.wire,
    this.label, {
    required this.hasWeight,
    this.hasDuration = false,
    this.hasDistance = false,
  });

  final String wire;
  final String label;

  /// Whether a weight column makes sense for this category.
  final bool hasWeight;

  /// Whether a duration column makes sense.
  final bool hasDuration;

  /// Whether a distance column makes sense.
  final bool hasDistance;

  /// Whether a reps column makes sense.
  bool get hasReps => !hasDuration && !hasDistance;

  static ExerciseCategory fromWire(String value) => values.firstWhere(
    (e) => e.wire == value,
    orElse: () => ExerciseCategory.barbell,
  );
}

enum SetType {
  warmup('warmup', 'Warming-up', 'W'),
  normal('normal', 'Gewone set', null),
  drop('drop', 'Drop', 'Drop'),
  failure('failure', 'Tot falen', 'F');

  const SetType(this.wire, this.label, this.marker);

  final String wire;
  final String label;

  /// Shown instead of the set number. `null` means: show the number.
  final String? marker;

  /// Warm-up sets never count towards volume or personal records.
  bool get countsTowardsVolume => this != SetType.warmup;

  /// Whether it is a set of its own. A drop is a branch of the set above it:
  /// its kilos count, but the two together are one set (DECISIONS 382).
  bool get isOwnSet => this == SetType.normal || this == SetType.failure;

  static SetType fromWire(String value) =>
      values.firstWhere((e) => e.wire == value, orElse: () => SetType.normal);
}

/// What a set to failure is on the RPE scale: nothing left.
const double kFailureRpe = 10;

/// How heavy a finished session felt, as the user rated it.
///
/// It is the one thing about a session the app cannot measure: the same tonnage
/// on a bad night is not the same session. The factor multiplies the estimated
/// recovery time.
enum PerceivedEffort {
  veryEasy('very_easy', 'Heel licht', 0.75),
  easy('easy', 'Licht', 0.9),
  normal('normal', 'Normaal', 1),
  hard('hard', 'Zwaar', 1.15),
  allOut('all_out', 'Alles gegeven', 1.3);

  const PerceivedEffort(this.wire, this.label, this.recoveryFactor);

  final String wire;
  final String label;

  /// What it does to the estimated recovery time.
  final double recoveryFactor;

  static PerceivedEffort? fromWire(String? value) {
    if (value == null) return null;
    for (final effort in values) {
      if (effort.wire == value) return effort;
    }
    return null;
  }
}

/// A run or a ride, recorded by another app or on a machine in FitLog.
///
/// Two kinds from outside and no more: those load the legs enough to matter
/// for a strength log. A walk, a swim or a yoga class is read past.
enum CardioKind {
  running('running', 'loop'),
  cycling('cycling', 'fietstocht'),

  // Only from a machine in FitLog itself (DECISIONS 384).
  crosstrainer('crosstrainer', 'sessie op de crosstrainer'),
  rowing('rowing', 'roeisessie'),
  stairs('stairs', 'sessie op de traploper');

  const CardioKind(this.wire, this.label);

  final String wire;

  /// How the recovery screen names one: "je loop van dinsdag".
  final String label;

  static CardioKind? fromWire(String? value) {
    for (final kind in values) {
      if (kind.wire == value) return kind;
    }
    return null;
  }
}

/// How a muscle feels, as the user says it.
///
/// Three answers and no more. A scale of ten would ask for a precision nobody
/// has about their own hamstrings, and the three that remain each mean
/// something different for the estimate: ready, nearly, not yet.
enum SorenessLevel {
  fresh('fresh', 'Fris'),
  stiff('stiff', 'Stijf'),
  sore('sore', 'Pijnlijk');

  const SorenessLevel(this.wire, this.label);

  final String wire;
  final String label;

  static SorenessLevel? fromWire(String? value) {
    for (final level in values) {
      if (level.wire == value) return level;
    }
    return null;
  }
}

/// What the app was picking when it was pushed out of memory.
///
/// Written down before the camera opens, so a photo Android hands back on the
/// next launch can be put where it was meant to go.
enum PickKind {
  progressPhoto('progress_photo'),
  exerciseFrame('exercise_frame');

  const PickKind(this.wire);

  final String wire;

  static PickKind? fromWire(String? value) {
    if (value == null) return null;
    for (final kind in values) {
      if (kind.wire == value) return kind;
    }
    return null;
  }
}

/// Which arm or leg a set was done with.
///
/// Only set while the exercise is being done one side at a time; a set done
/// with both hands has no side, and that absence is what tells the two apart
/// everywhere else.
enum SetSide {
  left('left', 'L', 'links'),
  right('right', 'R', 'rechts');

  const SetSide(this.wire, this.marker, this.label);

  final String wire;

  /// What the SET column appends to the number.
  final String marker;

  final String label;

  static SetSide? fromWire(String? value) {
    if (value == null) return null;
    for (final side in values) {
      if (side.wire == value) return side;
    }
    return null;
  }
}

enum PrType {
  maxWeight('max_weight', 'Zwaarste gewicht'),
  est1rm('est_1rm', 'Geschatte 1RM'),
  maxSetVolume('max_set_volume', 'Beste setvolume'),
  maxReps('max_reps', 'Meeste reps'),

  /// The longest you have held something: a plank, a hang, a carry.
  maxDuration('max_duration', 'Langste tijd'),

  /// The furthest you have covered in one go.
  maxDistance('max_distance', 'Verste afstand');

  const PrType(this.wire, this.label);

  final String wire;
  final String label;

  static PrType fromWire(String value) =>
      values.firstWhere((e) => e.wire == value, orElse: () => PrType.maxWeight);
}

enum MeasurementType {
  weight('weight', 'Gewicht', MeasurementUnit.kg),
  bodyFat('body_fat', 'Vetpercentage', MeasurementUnit.percent),
  neck('neck', 'Nek', MeasurementUnit.cm),
  chest('chest', 'Borst', MeasurementUnit.cm),
  waist('waist', 'Taille', MeasurementUnit.cm),
  hips('hips', 'Heupen', MeasurementUnit.cm),
  leftArm('left_arm', 'Arm links', MeasurementUnit.cm),
  rightArm('right_arm', 'Arm rechts', MeasurementUnit.cm),
  leftThigh('left_thigh', 'Dij links', MeasurementUnit.cm),
  rightThigh('right_thigh', 'Dij rechts', MeasurementUnit.cm),
  leftCalf('left_calf', 'Kuit links', MeasurementUnit.cm),
  rightCalf('right_calf', 'Kuit rechts', MeasurementUnit.cm);

  const MeasurementType(this.wire, this.label, this.unit);

  final String wire;
  final String label;
  final MeasurementUnit unit;

  static MeasurementType fromWire(String value) => values.firstWhere(
    (e) => e.wire == value,
    orElse: () => MeasurementType.weight,
  );
}

enum MeasurementUnit { kg, cm, percent }

enum PhotoPose {
  front('front', 'Voorkant'),
  side('side', 'Zijkant'),
  back('back', 'Achterkant');

  const PhotoPose(this.wire, this.label);

  final String wire;
  final String label;

  static PhotoPose fromWire(String value) =>
      values.firstWhere((e) => e.wire == value, orElse: () => PhotoPose.front);
}

enum Sex {
  male('male', 'Man'),
  female('female', 'Vrouw'),
  other('other', 'Anders'),
  undisclosed('undisclosed', 'Liever niet zeggen');

  const Sex(this.wire, this.label);

  final String wire;
  final String label;

  static Sex? fromWire(String? value) {
    if (value == null) return null;
    for (final s in values) {
      if (s.wire == value) return s;
    }
    return null;
  }
}

enum WeightUnit {
  kg('kg', 'kg'),
  lb('lb', 'lb');

  const WeightUnit(this.wire, this.label);

  final String wire;
  final String label;

  static WeightUnit fromWire(String value) =>
      values.firstWhere((e) => e.wire == value, orElse: () => WeightUnit.kg);
}

enum LengthUnit {
  cm('cm', 'cm'),
  inch('in', 'in');

  const LengthUnit(this.wire, this.label);

  final String wire;
  final String label;

  static LengthUnit fromWire(String value) =>
      values.firstWhere((e) => e.wire == value, orElse: () => LengthUnit.cm);
}

enum DistanceUnit {
  km('km', 'km'),
  mi('mi', 'mi');

  const DistanceUnit(this.wire, this.label);

  final String wire;
  final String label;

  static DistanceUnit fromWire(String value) =>
      values.firstWhere((e) => e.wire == value, orElse: () => DistanceUnit.km);
}

/// How an attempt at a record went.
enum AttemptAnswer {
  made('Gehaald'),
  missed('Niet gehaald'),

  /// Not lifted yet: back to an open attempt.
  open('Nog niet gedaan');

  const AttemptAnswer(this.label);

  final String label;
}

/// How the sessions of a schema are divided over the week.
///
/// [coach] leaves it to the coach; [custom] is the user's own, described in
/// their words next to it.
enum PlanSplit {
  coach('coach', 'Laat de coach kiezen'),
  fullBody('full_body', 'Full body'),
  upperLower('upper_lower', 'Upper/lower'),
  pushPullLegs('ppl', 'Push/pull/legs'),
  pushPullLegsPushPull('pplpp', 'Push/pull/legs/push/pull'),
  custom('custom', 'Custom');

  const PlanSplit(this.wire, this.label);

  final String wire;
  final String label;

  static PlanSplit fromWire(String? value) =>
      values.firstWhere((e) => e.wire == value, orElse: () => PlanSplit.coach);
}

/// Who sets the weights and repetitions of a schema, week after week.
///
/// [app] costs nothing: FitLog works it out from what you did. [coach]
/// costs a question a week, and the coach can weigh more than the numbers.
enum PlanProgression {
  app('app', 'FitLog'),
  coach('coach', 'Coach');

  const PlanProgression(this.wire, this.label);

  final String wire;
  final String label;

  static PlanProgression fromWire(String? value) => values.firstWhere(
    (e) => e.wire == value,
    orElse: () => PlanProgression.app,
  );
}

/// Where a schema is in its life.
enum PlanStatus {
  /// Being talked over with the coach; nothing changes until it starts.
  draft('draft'),

  /// The one being followed. There is at most one.
  running('running'),

  /// Finished, or stopped before its last week.
  done('done');

  const PlanStatus(this.wire);

  final String wire;

  static PlanStatus fromWire(String? value) =>
      values.firstWhere((e) => e.wire == value, orElse: () => PlanStatus.draft);
}

/// Where a session of a schema is while the schema is being built.
enum PlanSessionState {
  /// In the outline: a name, a day and a focus, no exercises yet.
  planned('planned'),

  /// Built by the coach, waiting for the user's Goedkeuren.
  proposed('proposed'),

  /// Approved: it stays as it is unless the user asks for a change.
  approved('approved');

  const PlanSessionState(this.wire);

  final String wire;

  static PlanSessionState fromWire(String? value) => values.firstWhere(
    (e) => e.wire == value,
    orElse: () => PlanSessionState.approved,
  );
}

/// A moment at which the coach is asked something in the user's own words:
/// a geplande prompt (Instellingen → AI-coach → Geplande prompts).
///
/// In the order the settings list them.
enum CoachMoment {
  /// When a workout starts, at the top of it.
  before('before'),

  /// Right after a workout, on its summary.
  workout('workout'),

  /// The morning report, under Herstel.
  morning('morning'),

  /// The week overview, on Sunday evening.
  week('week'),

  /// The month overview, on the first of the month.
  month('month'),

  /// An exercise that stalls, on its card.
  plateau('plateau'),

  /// The check before a session says it had better wait.
  wait('wait'),

  /// A schema that is done.
  planDone('plan_done'),

  /// A milestone reached with a workout.
  milestone('milestone'),

  /// A new weighing, at most once a week.
  weighing('weighing'),

  /// Some days without training: a message in the chat.
  idle('idle'),

  /// A day and hour of the user's choosing: a message in the chat.
  free('free'),

  /// The year overview, on the first of January. Down here, because the place of a
  /// moment is the number of its notification.
  year('year'),

  /// Right after a cardio session, on its summary. After the year for that
  /// same reason.
  cardio('cardio');

  const CoachMoment(this.wire);

  final String wire;

  static CoachMoment? fromWire(String? value) {
    for (final moment in values) {
      if (moment.wire == value) return moment;
    }
    return null;
  }
}

/// How long the coach may answer a geplande prompt.
enum AnswerLength {
  short('short'),
  normal('normal'),
  long('long');

  const AnswerLength(this.wire);

  final String wire;

  static AnswerLength? fromWire(String? value) {
    for (final length in values) {
      if (length.wire == value) return length;
    }
    return null;
  }
}
