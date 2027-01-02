import 'package:drift/drift.dart';

// All ids are UUID v4 stored as TEXT. All instants are stored as INTEGER
// (unix milliseconds, UTC). Nothing in this file ever stores a non-metric
// value: kilograms, centimetres, metres and seconds only.

@DataClassName('UserProfileRow')
class UserProfileTable extends Table {
  @override
  String get tableName => 'user_profile';

  TextColumn get id => text()();
  TextColumn get displayName => text().named('display_name').nullable()();

  /// Unix millis, UTC, midnight of the birth date.
  IntColumn get birthDate => integer().named('birth_date').nullable()();

  /// `male` | `female` | `other` | `undisclosed`.
  TextColumn get sex => text().nullable()();
  RealColumn get heightCm => real().named('height_cm').nullable()();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('AppSettingsRow')
class AppSettingsTable extends Table {
  @override
  String get tableName => 'app_settings';

  TextColumn get id => text()();

  /// `kg` | `lb`.
  TextColumn get unitWeight =>
      text().named('unit_weight').withDefault(const Constant('kg'))();

  /// `cm` | `in`.
  TextColumn get unitLength =>
      text().named('unit_length').withDefault(const Constant('cm'))();

  /// `km` | `mi`.
  TextColumn get unitDistance =>
      text().named('unit_distance').withDefault(const Constant('km'))();

  IntColumn get defaultRestSeconds =>
      integer().named('default_rest_seconds').withDefault(const Constant(90))();
  BoolColumn get restSoundEnabled =>
      boolean().named('rest_sound_enabled').withDefault(const Constant(true))();
  BoolColumn get setCheckSoundEnabled => boolean()
      .named('set_check_sound_enabled')
      .withDefault(const Constant(true))();
  BoolColumn get prAlertEnabled =>
      boolean().named('pr_alert_enabled').withDefault(const Constant(true))();

  /// When the last encrypted backup was written, in unix millis.
  ///
  /// It is written before the database snapshot is taken, so the value inside
  /// a backup is that backup's own moment: after a restore the reminder is
  /// right without any extra bookkeeping.
  IntColumn get lastBackupAt => integer().named('last_backup_at').nullable()();

  /// The folder an automatic backup goes to every week, as the content URI
  /// Android handed over when you picked it; null when it is off.
  TextColumn get autoBackupFolder =>
      text().named('auto_backup_folder').nullable()();

  /// One of [PickKind] while a photo is being picked, null otherwise.
  ///
  /// Android may kill the app while the camera is in front of it. The note
  /// survives that, and is what tells the next launch where the picture it
  /// gets handed back belongs.
  TextColumn get pendingPickKind =>
      text().named('pending_pick_kind').nullable()();

  /// What the pending pick was for: a pose, or an exercise and a slot.
  TextColumn get pendingPickRef =>
      text().named('pending_pick_ref').nullable()();

  /// `system` | `light` | `dark`. Defaults to dark: this app is dark first.
  TextColumn get themeMode =>
      text().named('theme_mode').withDefault(const Constant('dark'))();
  TextColumn get locale => text().withDefault(const Constant('nl'))();
  BoolColumn get onboardingDone =>
      boolean().named('onboarding_done').withDefault(const Constant(false))();

  /// Set once the bundled exercise catalogue has been imported.
  BoolColumn get exercisesSeeded =>
      boolean().named('exercises_seeded').withDefault(const Constant(false))();

  /// Which build of the bundled catalogue this database has been brought up
  /// to, so a correction to it can reach a database that was seeded long ago.
  ///
  /// The catalogue is only imported once, on the very first start. Without
  /// this, fixing a wrong exercise type in the asset would reach new installs
  /// and no one else.
  IntColumn get seedVersion =>
      integer().named('seed_version').withDefault(const Constant(0))();

  /// Barbell weight in kg used by the plate calculator.
  RealColumn get barWeightKg =>
      real().named('bar_weight_kg').withDefault(const Constant(20.0))();

  /// JSON array of available plate weights in kg, per side.
  TextColumn get availablePlatesKg => text()
      .named('available_plates_kg')
      .withDefault(const Constant('[25,20,15,10,5,2.5,1.25]'))();

  /// Whether every set asks for an RPE as well.
  ///
  /// Off by default: it is one more number per set, and most people do not
  /// want to score every set they do. Turn it on and the estimate of how long
  /// a muscle needs starts listening to it.
  BoolColumn get trackRpe =>
      boolean().named('track_rpe').withDefault(const Constant(false))();

  /// Whether a night asks for its light, REM and deep sleep as well.
  ///
  /// Off by default: most people know when they went to bed and when they got
  /// up, and nothing more. Whoever has a watch that reports the stages can
  /// keep them here too.
  BoolColumn get trackSleepStages => boolean()
      .named('track_sleep_stages')
      .withDefault(const Constant(false))();

  /// Whether the recovery screen asks how much you drank.
  ///
  /// Off by default. It matters for recovery only in larger amounts, and a
  /// drinks counter is not something to put in front of everyone who opens a
  /// training log.
  BoolColumn get trackAlcohol =>
      boolean().named('track_alcohol').withDefault(const Constant(false))();

  /// Whether the user connected Health Connect. Off until they do, and the
  /// app never asks Health Connect anything before that.
  BoolColumn get healthConnectEnabled => boolean()
      .named('health_connect_enabled')
      .withDefault(const Constant(false))();

  /// Whether FitLog fills in the night itself, from when the screen of this
  /// phone went on and off (DECISIONS 405). Off until the user switches it
  /// on and lets it in Android's own list.
  BoolColumn get phoneSleepEnabled => boolean()
      .named('phone_sleep_enabled')
      .withDefault(const Constant(false))();

  /// The last morning, as `yyyymmdd`, FitLog filled in that way. A night up
  /// to then that is not there was taken out by the user, and stays out.
  IntColumn get phoneSleepUntil =>
      integer().named('phone_sleep_until').nullable()();

  /// When the last import finished, so the next one only asks for what is
  /// new - and a couple of days before it, for data a watch sends late.
  IntColumn get healthConnectSyncedAt =>
      integer().named('health_connect_synced_at').nullable()();

  /// Whether finished sessions are written to Health Connect as well, so
  /// other health apps see them. Off until you turn it on.
  BoolColumn get healthConnectWriteWorkouts => boolean()
      .named('health_connect_write_workouts')
      .withDefault(const Constant(false))();

  /// Whether the coach is told your age, sex and height with every
  /// question. Off until you switch it on: it is personal, and the coach
  /// works without it.
  BoolColumn get coachSeesProfile => boolean()
      .named('coach_sees_profile')
      .withDefault(const Constant(false))();

  /// Whether the coach may read what came in through Health Connect: the
  /// nights, heart readings, steps, runs and rides, and what FitLog works
  /// out from them. Off until you switch it on, for everyone - also for
  /// someone who used the coach before there was a choice. What you filled
  /// in yourself it sees either way.
  BoolColumn get coachSeesHealth =>
      boolean().named('coach_sees_health').withDefault(const Constant(false))();

  /// Whether the coach keeps notes about you between conversations - a
  /// goal, an injury, when you train - and gets them with every question.
  /// On: every note can be seen, changed and wiped, and this switched off.
  BoolColumn get coachMemory =>
      boolean().named('coach_memory').withDefault(const Constant(true))();

  /// How much lighter a deload makes a routine, as the start sheet proposes
  /// it: fewer working sets, less weight, fewer reps (and seconds), each in
  /// percent. Half the sets and a tenth of the weight, until you choose.
  IntColumn get deloadSetsPercent =>
      integer().named('deload_sets_percent').withDefault(const Constant(50))();
  IntColumn get deloadWeightPercent => integer()
      .named('deload_weight_percent')
      .withDefault(const Constant(10))();
  IntColumn get deloadRepsPercent =>
      integer().named('deload_reps_percent').withDefault(const Constant(0))();

  /// Drop sets and sets to failure left out of a deload: it is not the week
  /// to go to the limit.
  BoolColumn get deloadDropHardSets => boolean()
      .named('deload_drop_hard_sets')
      .withDefault(const Constant(true))();

  /// Whether a PR attempt may be started in a deload.
  BoolColumn get deloadPrAttempts => boolean()
      .named('deload_pr_attempts')
      .withDefault(const Constant(false))();

  /// How many days a deload lasts, and whether it starts `today` or next
  /// `monday` - what the start sheet has chosen when it opens.
  IntColumn get deloadDays =>
      integer().named('deload_days').withDefault(const Constant(7))();
  TextColumn get deloadStart =>
      text().named('deload_start').withDefault(const Constant('today'))();

  /// Whether Start proposes a deload when it is time, and when that is:
  /// after this many weeks of training without a break, or this many
  /// exercises standing still. Off with "Melding dempen", and only back on
  /// here.
  BoolColumn get deloadSuggest =>
      boolean().named('deload_suggest').withDefault(const Constant(true))();
  IntColumn get deloadSuggestWeeks =>
      integer().named('deload_suggest_weeks').withDefault(const Constant(6))();
  IntColumn get deloadSuggestStalled => integer()
      .named('deload_suggest_stalled')
      .withDefault(const Constant(2))();

  /// How many days Later puts the proposal away for, and until when it is
  /// away now.
  IntColumn get deloadLaterDays =>
      integer().named('deload_later_days').withDefault(const Constant(3))();
  IntColumn get deloadSnoozedUntil =>
      integer().named('deload_snoozed_until').nullable()();

  /// Whether every exercise in a running session says what to try today,
  /// from what you did last time. On until you switch it off.
  BoolColumn get progressionHints =>
      boolean().named('progression_hints').withDefault(const Constant(true))();

  /// Where you train, in your own words: the gym, and what it has or lacks.
  /// For the coach, when it picks exercises for you.
  TextColumn get coachGym => text().named('coach_gym').nullable()();

  /// Whether FitLog makes the morning report on its own, every day at
  /// [morningReportMinutes], with a notification. Off until switched on.
  BoolColumn get morningReportEnabled => boolean()
      .named('morning_report_enabled')
      .withDefault(const Constant(false))();

  /// Whether the weekly review comes with a notification every Sunday at
  /// eight in the evening. On until you switch it off.
  BoolColumn get weekReviewNotify =>
      boolean().named('week_review_notify').withDefault(const Constant(true))();

  /// When, in minutes after midnight: seven o'clock until changed.
  IntColumn get morningReportMinutes => integer()
      .named('morning_report_minutes')
      .withDefault(const Constant(420))();

  /// How many warm-up sets a newly added exercise starts with, 0 to 5.
  IntColumn get defaultWarmupSets =>
      integer().named('default_warmup_sets').withDefault(const Constant(0))();

  /// How many warm-up rungs a PR attempt is pre-filled with, 2 to 8.
  IntColumn get prDefaultWarmupSets => integer()
      .named('pr_default_warmup_sets')
      .withDefault(const Constant(4))();

  /// The pulley a cable or machine exercise starts with when you have never
  /// done it before (DECISIONS 372).
  RealColumn get defaultPulley =>
      real().named('default_pulley').withDefault(const Constant(1))();

  /// Whether the pulley stands under the name of a cable exercise, and of one
  /// on a machine.
  BoolColumn get pulleyOnCables =>
      boolean().named('pulley_on_cables').withDefault(const Constant(true))();
  BoolColumn get pulleyOnMachines => boolean()
      .named('pulley_on_machines')
      .withDefault(const Constant(false))();

  /// The last year whose overview was opened: until then Start points at it
  /// in the first days of January (DECISIONS 374).
  IntColumn get yearSeen => integer().named('year_seen').nullable()();

  /// What the tour after an update remembers (DECISIONS 406): the version up
  /// to which the news was handed over, null while that is not known.
  TextColumn get newsVersion => text().named('news_version').nullable()();

  /// The version that came before it: everything after this one is new to
  /// you. Null when FitLog does not know where you came from.
  TextColumn get newsBefore => text().named('news_before').nullable()();

  /// The ids of the news you have seen in the tour, with a comma between.
  TextColumn get newsSeen =>
      text().named('news_seen').withDefault(const Constant(''))();

  /// Whether the tour was left halfway.
  BoolColumn get tourRunning =>
      boolean().named('tour_running').withDefault(const Constant(false))();

  /// How many further attempts to offer after a successful one, 0 to 3.
  IntColumn get prDefaultExtraAttempts => integer()
      .named('pr_default_extra_attempts')
      .withDefault(const Constant(1))();

  /// Which blocks the Start tab shows and in what order, as the JSON that
  /// `parseHomeLayout` reads.
  ///
  /// Null means it has never been changed, which is what the default layout
  /// answers. A damaged value answers the same rather than throwing: the first
  /// screen of the app is the worst place to fail.
  TextColumn get homeLayout => text().named('home_layout').nullable()();

  /// The user's own Anthropic API key, or null when there is none.
  ///
  /// Null is the normal state and the one the app ships in: without a key the
  /// coach does not exist and nothing in the app opens a socket. It lives here
  /// rather than in the Keystore because here it is already behind the
  /// database key, and because a key that survives a restore is a key the user
  /// does not have to find again.
  TextColumn get anthropicApiKey =>
      text().named('anthropic_api_key').nullable()();

  /// Which model the coach talks to. Null means the app's own default.
  TextColumn get chatModel => text().named('chat_model').nullable()();

  /// A Hugging Face token, for drawing an illustration with an exercise.
  ///
  /// Its own key on purpose: a second service, a second thing that costs
  /// money, and a second thing to be able to take out again. Null - the state
  /// the app ships in - means no picture is ever generated, whatever else is
  /// switched on.
  TextColumn get imageApiKey => text().named('image_api_key').nullable()();

  /// Who does the drawing: 'hugging_face' or 'cloudflare'.
  ///
  /// Null means Hugging Face, which is what every database that had a drawing
  /// token before this column was using.
  TextColumn get imageProvider => text().named('image_provider').nullable()();

  /// The account a Cloudflare token belongs to.
  ///
  /// Cloudflare wants both: the token says who you are, the account says whose
  /// daily allowance is being spent. Null for anyone who does not use it.
  TextColumn get imageAccountId =>
      text().named('image_account_id').nullable()();

  /// Whether a drawing may try to show the kit the exercise uses.
  ///
  /// It is a try, not a promise: a model that does not know your machine
  /// draws one that does not exist, and the arms then follow the invented
  /// machine instead of the movement. Null - what every row starts as - means
  /// yes, which is what the app did before there was a choice.
  BoolColumn get imageEquipment =>
      boolean().named('image_equipment').nullable()();

  /// How many calls a day the user wants to allow themselves, or null for the
  /// app's own starting figure.
  ///
  /// Their number, not the service's: no API tells a client what is left of a
  /// free tier, so this is a budget the user sets and the app measures against
  /// what it actually sent.
  IntColumn get coachDailyLimit =>
      integer().named('coach_daily_limit').nullable()();

  /// Which service the key belongs to, when the user has said so themselves.
  ///
  /// Null means "work it out from the key", which is right almost always and
  /// wrong exactly when a service invents a new key format. This column is
  /// what stops that from needing a new release.
  TextColumn get chatProvider => text().named('chat_provider').nullable()();

  /// Seconds of background time before the app locks. 0 = immediately,
  /// -1 = never.
  IntColumn get autoLockSeconds =>
      integer().named('auto_lock_seconds').withDefault(const Constant(60))();

  /// Whether the app locks while a workout runs, too. Off: in the gym you
  /// switch to your music all the time, and the notification's buttons
  /// stop working behind the lock (DECISIONS 279).
  BoolColumn get lockDuringWorkout => boolean()
      .named('lock_during_workout')
      .withDefault(const Constant(false))();

  /// Whether text follows Android's size above 1.4, up to 2.0. Off: the
  /// layouts are made for 1.4, and a fuller screen is a choice
  /// (DECISIONS 307).
  BoolColumn get largeText =>
      boolean().named('large_text').withDefault(const Constant(false))();

  /// Whether the supplements you take come with a notification at their
  /// hour. On until you switch it off (DECISIONS 315).
  BoolColumn get supplementReminders => boolean()
      .named('supplement_reminders')
      .withDefault(const Constant(true))();

  /// Whether FitLog keeps track of what you eat. Off: the whole of it is
  /// hidden until you switch it on (DECISIONS 320).
  BoolColumn get trackNutrition =>
      boolean().named('track_nutrition').withDefault(const Constant(false))();

  /// Whether a barcode or a search may go to Open Food Facts. Off, and only
  /// on after you agreed to what goes there (DECISIONS 320).
  BoolColumn get nutritionOnline =>
      boolean().named('nutrition_online').withDefault(const Constant(false))();

  /// Whether you agreed that a photo of your plate goes to Gemini for an
  /// estimate. Off until you did; you can take it back (DECISIONS 320).
  BoolColumn get nutritionPhotoOk => boolean()
      .named('nutrition_photo_ok')
      .withDefault(const Constant(false))();

  /// Whether "Ook op Start?" was asked, so it is asked once.
  BoolColumn get nutritionHomeOffered => boolean()
      .named('nutrition_home_offered')
      .withDefault(const Constant(false))();

  /// Your daily targets; null for none. Entered by you or taken over from
  /// the coach, never worked out by FitLog itself (DECISIONS 320).
  RealColumn get targetKcal => real().named('target_kcal').nullable()();
  RealColumn get targetProtein => real().named('target_protein').nullable()();
  RealColumn get targetCarbs => real().named('target_carbs').nullable()();
  RealColumn get targetFat => real().named('target_fat').nullable()();

  /// Whether the intake of Voeding was done or skipped; it comes once, and
  /// not at all for whoever already has targets (DECISIONS 327).
  BoolColumn get nutritionIntakeDone => boolean()
      .named('nutrition_intake_done')
      .withDefault(const Constant(false))();

  /// What the intake was told: `lose`, `keep` or `gain`; `low`, `mid` or
  /// `high` training; `sitting`, `light` or `active` outside the gym. Null
  /// until told.
  TextColumn get nutritionGoal => text().named('nutrition_goal').nullable()();
  TextColumn get nutritionTraining =>
      text().named('nutrition_training').nullable()();
  TextColumn get nutritionDailyActivity =>
      text().named('nutrition_daily_activity').nullable()();

  /// The ISO week (`yyyyww`) whose adjusted target was offered last: once a
  /// week, taken or not (DECISIONS 330).
  IntColumn get nutritionAdaptWeek =>
      integer().named('nutrition_adapt_week').nullable()();

  /// Extra kcal on a training day, taken off the rest days so the week
  /// stays the same; 0 for none.
  IntColumn get nutritionTrainExtra =>
      integer().named('nutrition_train_extra').withDefault(const Constant(0))();

  /// Water to drink a day, in ml; null for no target.
  IntColumn get waterTargetMl =>
      integer().named('water_target_ml').nullable()();

  /// A reminder at [nutritionReminderMinute] when nothing was logged that
  /// day. Off.
  BoolColumn get nutritionReminder => boolean()
      .named('nutrition_reminder')
      .withDefault(const Constant(false))();
  IntColumn get nutritionReminderMinute => integer()
      .named('nutrition_reminder_minute')
      .withDefault(const Constant(1260))();

  /// Whether the intake was last finished with targets: both safety
  /// questions answered no and every value valid. Targets set any other way
  /// prove nothing, so adjusting them needs this (DECISIONS 330).
  BoolColumn get nutritionIntakeSafe => boolean()
      .named('nutrition_intake_safe')
      .withDefault(const Constant(false))();

  /// Whether what you log is written to Health Connect too. Off.
  BoolColumn get nutritionHealthWrite => boolean()
      .named('nutrition_health_write')
      .withDefault(const Constant(false))();

  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column> get primaryKey => {id};
}

/// A muscle group the user added themselves.
///
/// Kept apart from the exercises because it has to survive without one: you
/// add "serratus" to be able to pick it, and the exercise that uses it comes
/// after. Deriving the list from the catalogue alone - which is what the
/// pickers used to do - means a group vanishes the moment nothing uses it.
@DataClassName('CustomMuscleRow')
class CustomMusclesTable extends Table {
  @override
  String get tableName => 'custom_muscles';

  /// Lower case, because that is the key every other table joins on.
  TextColumn get name => text()();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {name};
}

/// Kit the user added themselves, for the same reason.
@DataClassName('CustomEquipmentRow')
class CustomEquipmentTable extends Table {
  @override
  String get tableName => 'custom_equipment';

  TextColumn get name => text()();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {name};
}

/// A name of your own for a way of training.
///
/// The eight built-in categories are not a list of names, they are a list of
/// behaviours: each one decides which columns a set has. So an added category
/// cannot invent a new one - it borrows one. [base] is the built-in category
/// it counts as; the name is yours.
@DataClassName('CustomCategoryRow')
class CustomCategoriesTable extends Table {
  @override
  String get tableName => 'custom_categories';

  TextColumn get name => text()();

  /// The wire value of the [ExerciseCategory] this one is measured as.
  TextColumn get base => text()();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {name};
}

/// One conversation with the coach.
///
/// Threads rather than one endless log: a question about your bench in March
/// and a question about your knee in June have nothing to say to each other,
/// and every message of a thread is sent again with the next one.
@DataClassName('ChatThreadRow')
class ChatThreadsTable extends Table {
  @override
  String get tableName => 'chat_threads';

  TextColumn get id => text()();

  /// The first thing you asked, shortened. Named by you, never by the model.
  TextColumn get title => text()();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();

  /// The workout this is the conversation of: the one the Chat tab and the
  /// coach in the island share while it runs. No reference on purpose - a
  /// workout thrown away leaves the conversation as an ordinary one.
  TextColumn get workoutId => text().named('workout_id').nullable()();

  /// The schema this is the conversation of: where it was made, and where
  /// the coach says what it would change. No reference, like [workoutId].
  TextColumn get planId => text().named('plan_id').nullable()();

  /// The folder you put it in, or null for none. No reference, like
  /// [workoutId]: a folder taken away leaves its conversations loose.
  TextColumn get folderId => text().named('folder_id').nullable()();

  /// Pinned at the top of the panel, above the folders.
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// One request to the coach's service, the moment it was sent: what the
/// day limit counts (DECISIONS 249). Kept apart from what was answered, so a
/// request that failed counts as well, and deleting the conversations does
/// not reset the day. Only the last few days are kept.
@DataClassName('CoachRequestRow')
class CoachRequestsTable extends Table {
  @override
  String get tableName => 'coach_requests';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get at => integer()();
}

/// A folder of conversations you come back to, in the panel of the coach.
@DataClassName('ChatFolderRow')
class ChatFoldersTable extends Table {
  @override
  String get tableName => 'chat_folders';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().named('sort_order')();

  /// Folded shut in the panel, the way a folder of routines can be on
  /// Trainen.
  BoolColumn get isCollapsed =>
      boolean().named('is_collapsed').withDefault(const Constant(false))();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ChatMessageRow')
class ChatMessagesTable extends Table {
  @override
  String get tableName => 'chat_messages';

  TextColumn get id => text()();
  TextColumn get threadId => text()
      .named('thread_id')
      .references(ChatThreadsTable, #id, onDelete: KeyAction.cascade)();

  /// `user` or `assistant`.
  TextColumn get role => text()();
  TextColumn get content => text()();

  /// What the coach looked up in your database while answering, as a JSON
  /// array of readable lines.
  ///
  /// Kept with the message because "what did it get to see about me" is a
  /// question you should be able to answer later, not only in the second the
  /// answer arrives.
  TextColumn get lookups => text().nullable()();

  /// The one photo a question could carry before v49, as a file name in the
  /// photo directory. Read, never written any more: a newer question keeps
  /// its photos in [imageFiles]. Left where it is rather than moved, because
  /// a migration does not rewrite a column of the user's (DATA_MODEL).
  TextColumn get imageFile => text().named('image_file').nullable()();

  /// The photos the user sent with this question - up to four - as a JSON
  /// array of file names in the photo directory: the same directory, and the
  /// same reconcile, as progress photos and exercise frames. `[]` for none.
  TextColumn get imageFiles =>
      text().named('image_files').withDefault(const Constant('[]'))();

  /// What the coach offered to add, as JSON, or null for an ordinary answer.
  ///
  /// A proposal, not a change: the coach can describe an exercise or a routine
  /// but cannot write one. The card in the chat carries a button, and tapping
  /// it is what creates the thing - so the row in your logbook is always
  /// something you did.
  TextColumn get proposals => text().nullable()();

  /// How many calls to the service this answer took: one, plus one for every
  /// round of looking something up. A free tier counts calls, not questions.
  IntColumn get requests => integer().nullable()();

  IntColumn get inputTokens => integer().named('input_tokens').nullable()();
  IntColumn get outputTokens => integer().named('output_tokens').nullable()();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ExerciseRow')
class ExercisesTable extends Table {
  @override
  String get tableName => 'exercises';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get primaryMuscle => text().named('primary_muscle')();

  /// JSON array of muscle names.
  TextColumn get secondaryMuscles =>
      text().named('secondary_muscles').withDefault(const Constant('[]'))();
  TextColumn get equipment => text().nullable()();

  /// One of [ExerciseCategory]. Always set, also for an exercise that carries
  /// a category of the user's own: that name is a label on top of one of
  /// these, and everything that reasons about sets reads this column.
  TextColumn get category => text()();

  /// The name of the user's own category, if they picked one.
  ///
  /// Null means the exercise simply is its [category]. A name here changes
  /// nothing about how the exercise is logged - only what it is called.
  TextColumn get customCategory => text().named('custom_category').nullable()();
  TextColumn get instructions => text().nullable()();
  TextColumn get imageAsset => text().named('image_asset').nullable()();

  /// The two frames of a user-made exercise, as file names in the photo
  /// directory. Only the name is stored, for the same reason progress photos
  /// do it that way: the container path changes underneath an absolute one.
  TextColumn get startImageFile =>
      text().named('start_image_file').nullable()();
  TextColumn get endImageFile => text().named('end_image_file').nullable()();

  BoolColumn get isCustom =>
      boolean().named('is_custom').withDefault(const Constant(false))();

  /// Whether the pictures on this exercise were drawn by a model rather than
  /// taken by the user.
  ///
  /// Worth a column of its own: such a drawing looks convincing and is not a
  /// record of how the movement is done. Six months on, nobody remembers which
  /// of their own exercises got its picture that way - so the app says it.
  BoolColumn get imagesGenerated =>
      boolean().named('images_generated').withDefault(const Constant(false))();

  /// Set once the user has picked the type of this exercise themselves.
  ///
  /// The bundled catalogue can be wrong about how something is done - it had
  /// the plank down as a body-weight exercise, counted in repetitions - and
  /// correcting it in the app is faster than waiting for a new version. This
  /// marks that choice as the user's, so a later correction to the catalogue
  /// leaves it alone rather than quietly undoing it.
  BoolColumn get categoryOverridden => boolean()
      .named('category_overridden')
      .withDefault(const Constant(false))();
  BoolColumn get isArchived =>
      boolean().named('is_archived').withDefault(const Constant(false))();

  /// Starred by the user, from the catalogue or from the exercise itself.
  ///
  /// A way to find back the handful you actually do among the hundreds the
  /// catalogue has. The seeder never writes this column after the first
  /// fill, so a catalogue update cannot take a star away.
  BoolColumn get isFavourite =>
      boolean().named('is_favourite').withDefault(const Constant(false))();

  /// The weight the user works towards on this exercise, or null. Like the
  /// star, the seeder never writes it (DECISIONS 370).
  RealColumn get goalKg => real().named('goal_kg').nullable()();

  /// The pulley this exercise is usually done on: 2 means 90 on the stack
  /// pulls as 45. Null until one was chosen, which counts as 1. Like the
  /// star, the seeder never writes it (DECISIONS 372).
  RealColumn get pulley => real().nullable()();

  /// The machine you were last on (DECISIONS 373), or null. No reference: the
  /// machine points here already, and one that is taken away is cleared.
  TextColumn get machineId => text().named('machine_id').nullable()();

  /// You keep this one level, or let it drop, on purpose: FitLog says nothing
  /// about it standing still. Like the star, the seeder never writes it
  /// (DECISIONS 375).
  BoolColumn get stallMuted =>
      boolean().named('stall_muted').withDefault(const Constant(false))();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {id};
}

/// What you chose to do about an exercise that stood still or dropped
/// (DECISIONS 375).
@TableIndex(name: 'idx_stall_steps_exercise', columns: {#exerciseId})
@DataClassName('StallStepRow')
class StallStepsTable extends Table {
  @override
  String get tableName => 'stall_steps';

  TextColumn get id => text()();
  TextColumn get exerciseId => text()
      .named('exercise_id')
      .references(ExercisesTable, #id, onDelete: KeyAction.cascade)();

  /// One of `StallKind`.
  TextColumn get kind => text()();
  IntColumn get startedAt => integer().named('started_at')();

  /// When another took its place, or you put away that it helped.
  IntColumn get endedAt => integer().named('ended_at').nullable()();

  /// What it asks for, where it asks for a number.
  RealColumn get weightKg => real().named('weight_kg').nullable()();
  IntColumn get reps => integer().nullable()();

  /// The machine that weight is for, or null. No reference: a machine is
  /// never deleted, only taken out of the choice.
  TextColumn get machineId => text().named('machine_id').nullable()();

  /// The best of the exercise when it began: what it has to beat.
  RealColumn get bestBefore => real().named('best_before')();

  @override
  Set<Column> get primaryKey => {id};
}

/// A machine you do an exercise on: what you call it, how you set it up, and
/// its pulley (DECISIONS 373).
@TableIndex(name: 'idx_exercise_machines_exercise', columns: {#exerciseId})
@DataClassName('ExerciseMachineRow')
class ExerciseMachinesTable extends Table {
  @override
  String get tableName => 'exercise_machines';

  TextColumn get id => text()();
  TextColumn get exerciseId => text()
      .named('exercise_id')
      .references(ExercisesTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();

  /// The seat, the height, the handle: one line, in your own words.
  TextColumn get setup => text().nullable()();
  RealColumn get pulley => real().withDefault(const Constant(1))();

  /// Taken out of the choice; the sessions done on it still name it.
  BoolColumn get isArchived =>
      boolean().named('is_archived').withDefault(const Constant(false))();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RoutineFolderRow')
class RoutineFoldersTable extends Table {
  @override
  String get tableName => 'routine_folders';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().named('sort_order')();

  /// The folder whose routines the coach may change. There is at most one,
  /// and a routine only gets in with the user's say-so.
  BoolColumn get isCoach =>
      boolean().named('is_coach').withDefault(const Constant(false))();

  /// Folded shut on the Trainen tab, so a folder you rarely open - a
  /// friend's routines - stays out of the way until you do.
  BoolColumn get isCollapsed =>
      boolean().named('is_collapsed').withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// A routine as it was before something changed it, to put it back.
///
/// Kept before every change the coach makes and before every restore, so
/// nothing the coach does is final.
@TableIndex(name: 'idx_routine_versions_routine', columns: {#routineId})
@DataClassName('RoutineVersionRow')
class RoutineVersionsTable extends Table {
  @override
  String get tableName => 'routine_versions';

  TextColumn get id => text()();
  TextColumn get routineId => text()
      .named('routine_id')
      .references(RoutinesTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get savedAt => integer().named('saved_at')();

  /// Why it was kept: what was about to change.
  TextColumn get note => text().nullable()();

  /// The routine as JSON: its name and notes, and every exercise and set.
  TextColumn get content => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RoutineRow')
class RoutinesTable extends Table {
  @override
  String get tableName => 'routines';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get folderId => text()
      .named('folder_id')
      .nullable()
      .references(RoutineFoldersTable, #id, onDelete: KeyAction.setNull)();
  IntColumn get sortOrder => integer().named('sort_order')();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();
  IntColumn get lastPerformedAt =>
      integer().named('last_performed_at').nullable()();

  /// A position in `AppColors.routinePalette`, a colour of your own as an
  /// opaque ARGB value, or null for no colour (DECISIONS 354).
  IntColumn get colorIndex => integer().named('color_index').nullable()();

  /// Starred by the user as one of the routines they actually do.
  ///
  /// What the home-screen shortcuts are picked from. You may star as many as
  /// you like; the launcher only has room for a few, so the ones you use most
  /// get those places.
  BoolColumn get isFavourite =>
      boolean().named('is_favourite').withDefault(const Constant(false))();

  /// The weekdays this routine is planned on, as a `WeekdaySet` mask.
  ///
  /// Zero means unplanned, which is what every routine was before a schedule
  /// existed and what the dashboard falls back from. Deliberately not part of
  /// `RoutineDraft`: a routine you receive over QR must not bring someone
  /// else's Monday with it.
  IntColumn get scheduledDays =>
      integer().named('scheduled_days').withDefault(const Constant(0))();

  /// The schema this routine is a session of. Such a routine lives under
  /// Schema's, not among your own workouts, and its order is the schema's.
  /// No reference: a column with one cannot be dropped from a test database
  /// that plays an older version.
  TextColumn get planId => text().named('plan_id').nullable()();

  /// The weekday the session is meant for - a guide, not an appointment: a
  /// session counts in the week it is done, on whatever day.
  IntColumn get planWeekday => integer().named('plan_weekday').nullable()();

  /// What the session is for, from the schema's outline: "borst zwaar,
  /// schouders, triceps". What the coach builds it to.
  TextColumn get planFocus => text().named('plan_focus').nullable()();

  /// One of `PlanSessionState`: only outlined, proposed by the coach, or
  /// approved by the user. A schema starts once every session is approved.
  /// Approved for everything from before the step by step: those were whole.
  TextColumn get planState =>
      text().named('plan_state').withDefault(const Constant('approved'))();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_routine_exercises_routine', columns: {#routineId})
@DataClassName('RoutineExerciseRow')
class RoutineExercisesTable extends Table {
  @override
  String get tableName => 'routine_exercises';

  TextColumn get id => text()();
  TextColumn get routineId => text()
      .named('routine_id')
      .references(RoutinesTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get exerciseId =>
      text().named('exercise_id').references(ExercisesTable, #id)();
  IntColumn get sortOrder => integer().named('sort_order')();
  IntColumn get restSeconds => integer().named('rest_seconds').nullable()();
  IntColumn get supersetGroup => integer().named('superset_group').nullable()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(
  name: 'idx_routine_sets_routine_exercise',
  columns: {#routineExerciseId},
)
@DataClassName('RoutineSetRow')
class RoutineSetsTable extends Table {
  @override
  String get tableName => 'routine_sets';

  TextColumn get id => text()();
  TextColumn get routineExerciseId => text()
      .named('routine_exercise_id')
      .references(RoutineExercisesTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortOrder => integer().named('sort_order')();

  /// One of [SetType].
  TextColumn get setType =>
      text().named('set_type').withDefault(const Constant('normal'))();
  IntColumn get targetReps => integer().named('target_reps').nullable()();
  RealColumn get targetWeightKg =>
      real().named('target_weight_kg').nullable()();
  IntColumn get targetDurationSeconds =>
      integer().named('target_duration_seconds').nullable()();

  /// Always metres, like everywhere else.
  RealColumn get targetDistanceM =>
      real().named('target_distance_m').nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_workouts_started_at', columns: {#startedAt})
@DataClassName('WorkoutRow')
class WorkoutsTable extends Table {
  @override
  String get tableName => 'workouts';

  TextColumn get id => text()();
  TextColumn get routineId => text()
      .named('routine_id')
      .nullable()
      .references(RoutinesTable, #id, onDelete: KeyAction.setNull)();
  TextColumn get name => text()();
  IntColumn get startedAt => integer().named('started_at')();

  /// `NULL` marks the one and only running session.
  IntColumn get endedAt => integer().named('ended_at').nullable()();
  TextColumn get notes => text().nullable()();
  RealColumn get totalVolumeKg =>
      real().named('total_volume_kg').withDefault(const Constant(0))();
  IntColumn get totalSets =>
      integer().named('total_sets').withDefault(const Constant(0))();

  /// One of [PerceivedEffort], or null while the session has not been rated.
  TextColumn get perceivedEffort =>
      text().named('perceived_effort').nullable()();

  /// Copied from the routine when the session starts, the way the name is. A
  /// session keeps the colour it was done in, even if the routine is
  /// recoloured or deleted afterwards.
  IntColumn get colorIndex => integer().named('color_index').nullable()();
  IntColumn get durationSeconds =>
      integer().named('duration_seconds').withDefault(const Constant(0))();

  /// The id Health Connect gave this session when FitLog wrote it there, so
  /// it is written once and can be taken out again when you delete it here.
  /// Null for everything that was never written.
  TextColumn get healthConnectId =>
      text().named('health_connect_id').nullable()();

  /// Your heart rate during this session, as a watch reported it through
  /// Health Connect: the average and the highest, in beats per minute. Null
  /// without a watch, or before it handed its readings over.
  IntColumn get avgHeartRate => integer().named('avg_heart_rate').nullable()();
  IntColumn get maxHeartRate => integer().named('max_heart_rate').nullable()();

  /// Started during a deload. Set once, at the start, and kept: a deload
  /// that is stopped or forgotten later does not change what this session
  /// was. Progress, plateaus and what is usual look past it.
  BoolColumn get isDeload =>
      boolean().named('is_deload').withDefault(const Constant(false))();

  /// Started lighter on its own, outside a deload: one session made lighter
  /// as a deload would, because you chose to - after the check before it,
  /// mostly. Also [isDeload], so what you can do looks past it; this tells
  /// it apart from a deload, whose week is a rest. One lighter session is
  /// not: its week and its sets count as any other.
  BoolColumn get isLight =>
      boolean().named('is_light').withDefault(const Constant(false))();

  /// The session of a schema this was done for: the id of that routine,
  /// copied at the start and never changed after. [routineId] is cleared
  /// when the routine goes; this is not, so a schema still knows the
  /// session was done whatever became of its exercises. Null for anything
  /// that was no session of a schema. No reference, for that reason.
  TextColumn get planSessionId => text().named('plan_session_id').nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_workout_exercises_workout', columns: {#workoutId})
@TableIndex(name: 'idx_workout_exercises_exercise', columns: {#exerciseId})
@DataClassName('WorkoutExerciseRow')
class WorkoutExercisesTable extends Table {
  @override
  String get tableName => 'workout_exercises';

  TextColumn get id => text()();
  TextColumn get workoutId => text()
      .named('workout_id')
      .references(WorkoutsTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get exerciseId =>
      text().named('exercise_id').references(ExercisesTable, #id)();
  IntColumn get sortOrder => integer().named('sort_order')();
  IntColumn get restSeconds =>
      integer().named('rest_seconds').withDefault(const Constant(90))();
  IntColumn get supersetGroup => integer().named('superset_group').nullable()();
  TextColumn get notes => text().nullable()();

  /// Marks this exercise as being done one arm or leg at a time.
  ///
  /// Lives on the session, not on the routine: it goes back to both hands
  /// every time you start the routine again, and you turn it on when you feel
  /// like doing it that way.
  BoolColumn get isUnilateral =>
      boolean().named('is_unilateral').withDefault(const Constant(false))();

  /// The pulley of the machine it was done on that day. The weights of the
  /// sets are what was really pulled; times this they are what the stack said
  /// (DECISIONS 372).
  RealColumn get pulley => real().withDefault(const Constant(1))();

  /// Which of your machines it was, or null when you did not say.
  TextColumn get machineId => text()
      .named('machine_id')
      .nullable()
      .references(ExerciseMachinesTable, #id, onDelete: KeyAction.setNull)();

  /// What a proposal for a stalled exercise put ready here, and what stood
  /// there before it, as JSON; null where nothing was, or once you said "not
  /// today" (DECISIONS 375).
  TextColumn get stallStep => text().named('stall_step').nullable()();

  /// Whether this exercise held an attempt, up to v70. Since then the set says
  /// so itself ([WorkoutSetsTable.isAttempt]); this and the two columns below
  /// are no longer read or written, only kept (DECISIONS 365).
  BoolColumn get isPrAttempt =>
      boolean().named('is_pr_attempt').withDefault(const Constant(false))();

  /// The weight the attempt was aiming for.
  RealColumn get prTargetWeightKg =>
      real().named('pr_target_weight_kg').nullable()();

  /// `success` | `failed` | `abandoned`, or null while it is still running.
  TextColumn get prResult => text().named('pr_result').nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(
  name: 'idx_workout_sets_workout_exercise',
  columns: {#workoutExerciseId},
)
@DataClassName('WorkoutSetRow')
class WorkoutSetsTable extends Table {
  @override
  String get tableName => 'workout_sets';

  TextColumn get id => text()();
  TextColumn get workoutExerciseId => text()
      .named('workout_exercise_id')
      .references(WorkoutExercisesTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortOrder => integer().named('sort_order')();

  /// One of [SetType]: `warmup` | `normal` | `drop` | `failure`.
  TextColumn get setType =>
      text().named('set_type').withDefault(const Constant('normal'))();
  RealColumn get weightKg => real().named('weight_kg').nullable()();
  IntColumn get reps => integer().nullable()();
  IntColumn get durationSeconds =>
      integer().named('duration_seconds').nullable()();
  RealColumn get distanceM => real().named('distance_m').nullable()();
  RealColumn get rpe => real().nullable()();

  /// One of [SetSide] while the exercise is done one side at a time, null
  /// otherwise. A left set and a right set are two separate sets: each carries
  /// its own weight and its own reps, because the two sides rarely match.
  TextColumn get side => text().nullable()();

  BoolColumn get isCompleted =>
      boolean().named('is_completed').withDefault(const Constant(false))();
  IntColumn get completedAt => integer().named('completed_at').nullable()();

  /// A set you deliberately did not do.
  ///
  /// Separate from [isCompleted] because those are two different answers: an
  /// empty set is one you have not got to yet, a skipped set is one you chose
  /// to leave out. Only the second is worth carrying into the next session,
  /// where the previous column says so instead of showing a dash.
  ///
  /// Separate from [setType] as well: skipping is not a kind of set. A
  /// warm-up you skip is still a warm-up, and folding the two together would
  /// lose the type and renumber everything below it.
  BoolColumn get isSkipped =>
      boolean().named('is_skipped').withDefault(const Constant(false))();

  /// An attempt at a record: one lift, answered with made or missed instead of
  /// ticked off (DECISIONS 365).
  BoolColumn get isAttempt =>
      boolean().named('is_attempt').withDefault(const Constant(false))();

  /// The attempt was lifted and did not go up.
  ///
  /// Never together with [isCompleted]: everything that counts keys on that
  /// one, and a missed attempt counts for nothing. It is not open either, so
  /// whoever asks what is left to do has to look here too.
  BoolColumn get isMissed =>
      boolean().named('is_missed').withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(
  name: 'idx_personal_records_exercise_type',
  columns: {#exerciseId, #recordType},
)
@DataClassName('PersonalRecordRow')
class PersonalRecordsTable extends Table {
  @override
  String get tableName => 'personal_records';

  TextColumn get id => text()();
  TextColumn get exerciseId => text()
      .named('exercise_id')
      .references(ExercisesTable, #id, onDelete: KeyAction.cascade)();

  /// One of [PrType]: `max_weight` | `est_1rm` | `max_set_volume` | `max_reps`.
  TextColumn get recordType => text().named('record_type')();
  RealColumn get value => real()();

  /// The set that produced this record.
  ///
  /// `ON DELETE SET NULL`: deleting a workout takes its sets with it, and a
  /// record that outlives its set must lose the reference rather than keep a
  /// dangling id. Without this constraint the row simply pointed at nothing.
  TextColumn get workoutSetId => text()
      .named('workout_set_id')
      .nullable()
      .references(WorkoutSetsTable, #id, onDelete: KeyAction.setNull)();
  IntColumn get achievedAt => integer().named('achieved_at')();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(
  name: 'idx_body_measurements_type_date',
  columns: {#type, #measuredAt},
)
@DataClassName('BodyMeasurementRow')
class BodyMeasurementsTable extends Table {
  @override
  String get tableName => 'body_measurements';

  TextColumn get id => text()();
  IntColumn get measuredAt => integer().named('measured_at')();

  /// One of [MeasurementType].
  TextColumn get type => text()();

  /// Always metric: kilograms for weight, percent for body fat, centimetres
  /// for every circumference.
  RealColumn get value => real()();
  TextColumn get note => text().nullable()();

  /// Null when entered in FitLog; otherwise the app that wrote it to Health
  /// Connect. An imported row's id is `hc:` and the record's own id, so a
  /// second import finds it instead of adding it again.
  TextColumn get source => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_progress_photos_taken_at', columns: {#takenAt})
@DataClassName('ProgressPhotoRow')
class ProgressPhotosTable extends Table {
  @override
  String get tableName => 'progress_photos';

  TextColumn get id => text()();
  IntColumn get takenAt => integer().named('taken_at')();

  /// File name inside `<app documents>/photos/`. The bytes never live in the
  /// database.
  TextColumn get fileName => text().named('file_name')();

  /// `front` | `side` | `back`.
  TextColumn get pose => text()();
  TextColumn get note => text().nullable()();

  /// The session this picture belongs to, if you said so.
  ///
  /// `SET NULL` rather than a cascade: clearing out your history should not
  /// take your photographs with it. The picture outlives the session; it just
  /// stops saying which one it was.
  TextColumn get workoutId => text()
      .named('workout_id')
      .nullable()
      .references(WorkoutsTable, #id, onDelete: KeyAction.setNull)();

  @override
  Set<Column> get primaryKey => {id};
}

/// How a muscle felt on a given day, in the user's own words.
///
/// The one thing in the recovery estimate that is observed rather than
/// derived. Everything else - load, RPE, failure sets - is a reason to expect
/// soreness; this is whether there was any.
///
/// One per muscle per day: asked again the same day, the newer answer
/// replaces the older one. The id says so - `<muscle>|<yyyymmdd>` - so a
/// second answer can never become a second row.
@TableIndex(name: 'idx_soreness_checked_at', columns: {#checkedAt})
@DataClassName('SorenessCheckRow')
class SorenessChecksTable extends Table {
  @override
  String get tableName => 'soreness_checks';

  TextColumn get id => text()();
  TextColumn get muscle => text()();

  /// When it was said, which is what the estimate measures against.
  IntColumn get checkedAt => integer().named('checked_at')();

  /// `fresh` | `stiff` | `sore`.
  TextColumn get level => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The source of a night FitLog worked out from the screen of this phone
/// (DECISIONS 405).
const String kPhoneNight = 'gsm';

/// One night: when you fell asleep and when you woke up.
///
/// Those two a person knows without a device, and they are what the recovery
/// estimate listens to. The stages - light, REM, deep - are there for whoever
/// has a watch that reports them and switched on the setting to fill them in;
/// they are kept and shown, not counted (see DECISIONS).
///
/// One per morning: the id is the day you woke up, `yyyymmdd`, so filling a
/// night in twice corrects it instead of adding a second one.
@TableIndex(name: 'idx_sleep_woke_at', columns: {#wokeAt})
@DataClassName('SleepEntryRow')
class SleepEntriesTable extends Table {
  @override
  String get tableName => 'sleep_entries';

  TextColumn get id => text()();
  IntColumn get fellAsleepAt => integer().named('fell_asleep_at')();
  IntColumn get wokeAt => integer().named('woke_at')();

  /// Minutes in each stage, when known. Null is "not filled in", which is
  /// something else than zero.
  IntColumn get lightMinutes => integer().named('light_minutes').nullable()();
  IntColumn get remMinutes => integer().named('rem_minutes').nullable()();
  IntColumn get deepMinutes => integer().named('deep_minutes').nullable()();

  /// Where the night came from: null when you filled it in yourself,
  /// [kPhoneNight] when FitLog worked it out from the screen of this phone,
  /// otherwise the app that wrote it to Health Connect.
  ///
  /// What you say yourself wins: an import never overwrites a night without a
  /// source, and correcting an imported night makes it yours.
  TextColumn get source => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// How much you drank on a day, in standard drinks.
///
/// One row per day, and only for days with something on them: a day you did
/// not fill in and a day you drank nothing say the same thing to the
/// estimate, so zero is stored as no row at all.
@DataClassName('DrinkDayRow')
class DrinkDaysTable extends Table {
  @override
  String get tableName => 'drink_days';

  /// The day, `yyyymmdd`.
  TextColumn get id => text()();

  /// Midnight at the start of that day, for reading a range back.
  IntColumn get day => integer()();

  /// Standard drinks of about ten grams of alcohol each.
  IntColumn get drinks => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// What a watch said about one day: heart rate variability and resting heart
/// rate, read from Health Connect.
///
/// One row per day, because that is how both are meant to be read: against
/// your own recent days, not as single measurements. HRV is the average of
/// the day's readings, resting heart rate the lowest.
@DataClassName('DailyVitalsRow')
class DailyVitalsTable extends Table {
  @override
  String get tableName => 'daily_vitals';

  /// The day, `yyyymmdd`.
  TextColumn get id => text()();

  /// Midnight at the start of that day.
  IntColumn get day => integer()();

  /// RMSSD in milliseconds.
  RealColumn get hrvMs => real().named('hrv_ms').nullable()();

  /// Beats per minute.
  RealColumn get restingHr => real().named('resting_hr').nullable()();

  /// True when [restingHr] was worked out by FitLog from the heart rate
  /// during the night, because the watch handed over none of its own. One
  /// from the watch replaces it, and never the other way round.
  BoolColumn get restingHrDerived => boolean()
      .named('resting_hr_derived')
      .withDefault(const Constant(false))();

  /// Blood oxygen during the night that ended this morning, in percent: the
  /// average and the lowest.
  RealColumn get spo2Avg => real().named('spo2_avg').nullable()();
  RealColumn get spo2Min => real().named('spo2_min').nullable()();

  /// Steps that day, as Health Connect counts them across every app that
  /// wrote any - a phone and a watch counting the same walk count it once.
  IntColumn get steps => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A run or a ride another app recorded, read from Health Connect.
///
/// Not a workout in FitLog's sense - no sets, no exercises - but it tires the
/// legs, and the recovery estimate should know. The id is `hc:` and the
/// record's own id.
@TableIndex(name: 'idx_cardio_started_at', columns: {#startedAt})
@DataClassName('CardioSessionRow')
class CardioSessionsTable extends Table {
  @override
  String get tableName => 'cardio_sessions';

  TextColumn get id => text()();
  IntColumn get startedAt => integer().named('started_at')();
  IntColumn get endedAt => integer().named('ended_at')();

  /// `running` or `cycling`.
  TextColumn get kind => text()();

  /// The app that recorded it.
  TextColumn get source => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A cardio machine of your gym (DECISIONS 384).
///
/// Taking one away only hides it: its sessions stay.
@DataClassName('CardioMachineRow')
class CardioMachinesTable extends Table {
  @override
  String get tableName => 'cardio_machines';

  TextColumn get id => text()();
  TextColumn get name => text()();

  /// One of `CardioMachineKind`.
  TextColumn get kind => text()();
  IntColumn get sortOrder => integer().named('sort_order')();
  IntColumn get createdAt => integer().named('created_at')();
  BoolColumn get isRemoved =>
      boolean().named('is_removed').withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// One thing a machine shows: a setting you change on the way, or a number
/// you read off at the end.
@TableIndex(name: 'idx_cardio_values_machine', columns: {#machineId})
@DataClassName('CardioValueRow')
class CardioValuesTable extends Table {
  @override
  String get tableName => 'cardio_values';

  TextColumn get id => text()();
  TextColumn get machineId => text()
      .named('machine_id')
      .references(CardioMachinesTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();

  /// Empty for a value without one.
  TextColumn get unit => text()();

  /// The name of a `CardioIcons`.
  TextColumn get icon => text()();

  /// One of `CardioRole`, or null for a value the app only keeps.
  TextColumn get role => text().nullable()();
  BoolColumn get isDuring => boolean().named('is_during')();
  BoolColumn get isOn =>
      boolean().named('is_on').withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().named('sort_order')();

  @override
  Set<Column> get primaryKey => {id};
}

/// A session on a machine. Not a workout: no sets and no volume.
@TableIndex(name: 'idx_cardio_workouts_started_at', columns: {#startedAt})
@DataClassName('CardioWorkoutRow')
class CardioWorkoutsTable extends Table {
  @override
  String get tableName => 'cardio_workouts';

  TextColumn get id => text()();
  TextColumn get machineId => text()
      .named('machine_id')
      .references(CardioMachinesTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get startedAt => integer().named('started_at')();

  /// `NULL` marks the one that is running.
  IntColumn get endedAt => integer().named('ended_at').nullable()();

  /// Since when it is paused, and how long it was before that.
  IntColumn get pausedAt => integer().named('paused_at').nullable()();
  IntColumn get pausedMs =>
      integer().named('paused_ms').withDefault(const Constant(0))();

  /// One of `CardioGoal` with its minutes or kilometres; null for free.
  TextColumn get goal => text().nullable()();
  RealColumn get goalAmount => real().named('goal_amount').nullable()();

  TextColumn get perceivedEffort =>
      text().named('perceived_effort').nullable()();
  TextColumn get notes => text().nullable()();

  /// From a watch, through Health Connect.
  IntColumn get avgHeartRate => integer().named('avg_heart_rate').nullable()();
  IntColumn get maxHeartRate => integer().named('max_heart_rate').nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A setting from a moment on, in time you were going.
@TableIndex(name: 'idx_cardio_changes_workout', columns: {#workoutId})
@DataClassName('CardioChangeRow')
class CardioChangesTable extends Table {
  @override
  String get tableName => 'cardio_changes';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get workoutId => text()
      .named('workout_id')
      .references(CardioWorkoutsTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get valueId => text()
      .named('value_id')
      .references(CardioValuesTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get atMs => integer().named('at_ms')();
  RealColumn get amount => real()();
}

/// What the machine said at the end.
@DataClassName('CardioResultRow')
class CardioResultsTable extends Table {
  @override
  String get tableName => 'cardio_results';

  TextColumn get workoutId => text()
      .named('workout_id')
      .references(CardioWorkoutsTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get valueId => text()
      .named('value_id')
      .references(CardioValuesTable, #id, onDelete: KeyAction.cascade)();
  RealColumn get amount => real()();

  @override
  Set<Column> get primaryKey => {workoutId, valueId};
}

/// One morning report: what the night and the recovery looked like, and the
/// few sentences the coach wrote about it.
///
/// One per morning, keyed `yyyymmdd`: making it again that day replaces it.
/// The facts are kept as they were that morning, not recomputed later - a
/// report is a note of what was known then.
@DataClassName('MorningReportRow')
class MorningReportsTable extends Table {
  @override
  String get tableName => 'morning_reports';

  /// The day, `yyyymmdd`.
  TextColumn get id => text()();

  IntColumn get createdAt => integer().named('created_at')();

  /// The facts, as JSON: the night, its score, the heart readings and the
  /// muscles still recovering.
  TextColumn get facts => text()();

  /// What the coach wrote. Null without a coach, or when asking it failed.
  TextColumn get coachText => text().named('coach_text').nullable()();

  /// Why there is no coach text although the coach is on.
  TextColumn get coachError => text().named('coach_error').nullable()();

  /// Why Health Connect could not be read just before, if it could not. The
  /// report is then made from what was already there.
  TextColumn get importError => text().named('import_error').nullable()();

  /// What asking the coach cost, for the daily bar. Null when it was not
  /// asked.
  IntColumn get requests => integer().nullable()();
  IntColumn get inputTokens => integer().named('input_tokens').nullable()();
  IntColumn get outputTokens => integer().named('output_tokens').nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A deload: a stretch of days in which every routine you start is a
/// lighter version of itself.
///
/// The plan is kept with it as it was chosen. The settings may change
/// afterwards; a deload that was planned or done does not.
/// What the coach remembers about you between conversations: short notes on
/// what the logbook does not hold - a goal, an injury, when and where you
/// train, how you like your answers. The coach writes them; you see, change
/// and wipe every one (Instellingen → AI-coach → Geheugen).
///
/// A number for an id rather than a uuid: the coach names a note by it, and
/// [3] is one token where a uuid is a dozen.
@DataClassName('CoachNoteRow')
class CoachNotesTable extends Table {
  @override
  String get tableName => 'coach_notes';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get note => text()();

  /// goal, limit, schedule, kit, style or other: what it is about.
  TextColumn get kind => text().withDefault(const Constant('other'))();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();
}

@DataClassName('DeloadWeekRow')
class DeloadWeeksTable extends Table {
  @override
  String get tableName => 'deload_weeks';

  TextColumn get id => text()();

  /// Midnight at the start of the first day.
  IntColumn get startDay => integer().named('start_day')();

  /// How many days, from [startDay]: a training week is not always seven.
  IntColumn get days => integer()();

  IntColumn get setsPercent => integer().named('sets_percent')();
  IntColumn get weightPercent => integer().named('weight_percent')();
  IntColumn get repsPercent => integer().named('reps_percent')();
  BoolColumn get dropHardSets => boolean().named('drop_hard_sets')();
  BoolColumn get prAttempts => boolean().named('pr_attempts')();

  /// Who started it: `user`, `suggestion` (the card on Start) or `coach`.
  TextColumn get source => text()();

  /// Stopped before its last day: the moment Stoppen was tapped.
  IntColumn get stoppedAt => integer().named('stopped_at').nullable()();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {id};
}

/// What the coach wrote about one week, with what it was shown.
///
/// One per week, keyed by its Monday, `yyyymmdd`: writing it again replaces
/// it. The numbers on the weekly review are worked out fresh every time it
/// opens; this keeps the coach's words, which cost money to have again.
@DataClassName('WeekReviewRow')
class WeekReviewsTable extends Table {
  @override
  String get tableName => 'week_reviews';

  /// The Monday, `yyyymmdd`.
  TextColumn get id => text()();

  /// That Monday at midnight.
  IntColumn get weekStart => integer().named('week_start')();
  IntColumn get createdAt => integer().named('created_at')();

  /// The facts the coach was given, as JSON.
  TextColumn get facts => text()();

  TextColumn get coachText => text().named('coach_text').nullable()();

  /// Why there is no text although the coach is on.
  TextColumn get coachError => text().named('coach_error').nullable()();

  /// What it cost, for the daily bar.
  IntColumn get requests => integer().nullable()();
  IntColumn get inputTokens => integer().named('input_tokens').nullable()();
  IntColumn get outputTokens => integer().named('output_tokens').nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A schema: a few weeks of training the coach lays out for a goal in the
/// user's words, and adjusts along the way.
///
/// The sessions are ordinary routines that carry its id. The weeks hold what
/// changes from one week to the next, as JSON (`PlanWeek`).
@DataClassName('TrainingPlanRow')
class TrainingPlansTable extends Table {
  @override
  String get tableName => 'training_plans';

  TextColumn get id => text()();
  TextColumn get name => text()();

  /// What the user wants from it, in their own words.
  TextColumn get goal => text()();

  /// One of `PlanSplit`; [splitNote] holds a custom one.
  TextColumn get split => text()();
  TextColumn get splitNote => text().named('split_note').nullable()();

  /// The days the user means to train, as a `WeekdaySet` mask.
  IntColumn get days => integer().withDefault(const Constant(0))();

  /// One of `PlanProgression`: who sets the numbers each week.
  TextColumn get progression => text().withDefault(const Constant('app'))();

  /// How many weeks, as the coach decided; null until it did.
  IntColumn get weeks => integer().nullable()();

  /// The weeks, as a JSON array of `PlanWeek`.
  TextColumn get pattern => text().nullable()();

  /// Working sets per muscle group per week, from the outline, as a JSON
  /// object: what every session is built towards.
  TextColumn get volume => text().nullable()();

  /// The outline - weeks, sessions and their focus - was approved, and the
  /// sessions may be built. Approved for a schema from before the step by
  /// step.
  BoolColumn get outlineApproved =>
      boolean().named('outline_approved').withDefault(const Constant(true))();

  /// When the outline as it stands was written: an older card of it offers
  /// no Goedkeuren.
  IntColumn get outlineAt => integer().named('outline_at').nullable()();

  /// One of `PlanStatus`.
  TextColumn get status => text().withDefault(const Constant('draft'))();

  /// Midnight at the start of the Monday of the first week.
  IntColumn get startDay => integer().named('start_day').nullable()();

  /// When it finished or was stopped.
  IntColumn get endedAt => integer().named('ended_at').nullable()();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column> get primaryKey => {id};
}

/// What the user asks the coach at a moment, one row per moment that was
/// ever changed. A moment without a row is as it comes: see `MomentPrompt`.
@DataClassName('CoachPromptRow')
class CoachPromptsTable extends Table {
  @override
  String get tableName => 'coach_prompts';

  /// One of `CoachMoment`.
  TextColumn get moment => text()();
  BoolColumn get enabled => boolean()();

  /// The user's words. Null is the moment's own, which can change with a
  /// new version of the app.
  TextColumn get prompt => text().nullable()();

  /// One of `AnswerLength`; null is the moment's own.
  TextColumn get length => text().nullable()();

  /// What else the moment needs, as the moment reads it: after how many
  /// days without training, or which day and hour. Null is its own.
  TextColumn get option => text().nullable()();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column> get primaryKey => {moment};
}

/// What the coach said about a workout, asked in the user's words: one per
/// workout, going with it when it is deleted.
@DataClassName('WorkoutAnswerRow')
class WorkoutAnswersTable extends Table {
  @override
  String get tableName => 'workout_answers';

  TextColumn get workoutId => text()
      .named('workout_id')
      .references(WorkoutsTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get createdAt => integer().named('created_at')();

  /// The words it was asked in, as they were then.
  TextColumn get prompt => text()();

  /// The facts the coach was given, as JSON.
  TextColumn get facts => text()();

  TextColumn get coachText => text().named('coach_text').nullable()();

  /// Why there is no text.
  TextColumn get coachError => text().named('coach_error').nullable()();

  /// What it cost, for the daily bar.
  IntColumn get requests => integer().nullable()();
  IntColumn get inputTokens => integer().named('input_tokens').nullable()();
  IntColumn get outputTokens => integer().named('output_tokens').nullable()();

  @override
  Set<Column> get primaryKey => {workoutId};
}

/// What the coach said at a moment other than after a workout, one row per
/// moment and what it was about: a workout that starts, an exercise that
/// stalls since a day, a month, a milestone.
///
/// What it was about is text the moment reads (`subject`), so a new moment
/// needs no new table. No reference to what it is about: a stalled exercise
/// or a month is no row to point at.
@DataClassName('MomentAnswerRow')
class MomentAnswersTable extends Table {
  @override
  String get tableName => 'moment_answers';

  /// One of `CoachMoment`.
  TextColumn get moment => text()();
  TextColumn get subject => text()();
  IntColumn get createdAt => integer().named('created_at')();

  /// The words it was asked in, as they were then.
  TextColumn get prompt => text()();

  /// The facts the coach was given, as JSON.
  TextColumn get facts => text()();

  TextColumn get coachText => text().named('coach_text').nullable()();
  TextColumn get coachError => text().named('coach_error').nullable()();

  /// The conversation the answer was put in, for a moment that answers in
  /// the chat; its cost is on the message there.
  TextColumn get threadId => text().named('thread_id').nullable()();

  /// What it cost, for the daily bar; null when it is on the message.
  IntColumn get requests => integer().nullable()();
  IntColumn get inputTokens => integer().named('input_tokens').nullable()();
  IntColumn get outputTokens => integer().named('output_tokens').nullable()();

  @override
  Set<Column> get primaryKey => {moment, subject};
}

/// A question of the user's own, as a button in the coach: one tap asks it.
@DataClassName('QuickQuestionRow')
class QuickQuestionsTable extends Table {
  @override
  String get tableName => 'quick_questions';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get question => text()();
  IntColumn get sortOrder => integer().named('sort_order')();
  IntColumn get createdAt => integer().named('created_at')();

  /// The name it is asked by after a / in the coach - `rug` for `/rug` -
  /// or null for none.
  TextColumn get command => text().nullable()();
}

/// A supplement you take: its name, the unit its dose is counted in, and
/// what you still have of it (DECISIONS 314).
@DataClassName('SupplementRow')
class SupplementsTable extends Table {
  @override
  String get tableName => 'supplements';

  TextColumn get id => text()();
  TextColumn get name => text()();

  /// One of `SupplementUnit`: g, mg, ug, ie, ml, capsule, tablet, scoop,
  /// drop.
  TextColumn get unit => text()();

  /// `food`, `empty` (on an empty stomach) or `any`.
  TextColumn get withFood =>
      text().named('with_food').withDefault(const Constant('any'))();

  /// What you still have, in [unit]; null when you do not keep count.
  RealColumn get stock => real().nullable()();

  /// When the notification that it is nearly gone was shown, so it comes
  /// once; cleared when you buy more.
  IntColumn get stockWarnedAt =>
      integer().named('stock_warned_at').nullable()();

  /// The training day it ends on, `yyyymmdd`, or null for no end.
  IntColumn get lastDay => integer().named('last_day').nullable()();

  TextColumn get note => text().nullable()();

  /// Kept, with its history, but nowhere counted.
  BoolColumn get paused => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().named('sort_order')();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column> get primaryKey => {id};
}

/// When a supplement is taken, and how much: at an hour on chosen weekdays,
/// or after a workout.
@DataClassName('SupplementMomentRow')
class SupplementMomentsTable extends Table {
  @override
  String get tableName => 'supplement_moments';

  TextColumn get id => text()();
  TextColumn get supplementId => text()
      .named('supplement_id')
      .references(SupplementsTable, #id, onDelete: KeyAction.cascade)();

  /// `time` or `after_workout`.
  TextColumn get kind => text()();

  /// Minutes after midnight, for a moment at an hour.
  IntColumn get minuteOfDay => integer().named('minute_of_day').nullable()();

  /// How much, in the supplement's unit.
  RealColumn get amount => real()();

  /// The weekdays, as a `WeekdaySet` mask; every day by default.
  IntColumn get weekdays => integer().withDefault(const Constant(0x7F))();
  IntColumn get sortOrder => integer().named('sort_order')();

  @override
  Set<Column> get primaryKey => {id};
}

/// One moment of one supplement on one training day: taken, with when and
/// how much, or skipped. No row is not taken (yet).
@DataClassName('SupplementIntakeRow')
class SupplementIntakesTable extends Table {
  @override
  String get tableName => 'supplement_intakes';

  TextColumn get id => text()();
  TextColumn get supplementId => text()
      .named('supplement_id')
      .references(SupplementsTable, #id, onDelete: KeyAction.cascade)();

  /// The moment it was for; null once that moment is gone, so the history
  /// stays.
  TextColumn get momentId => text()
      .named('moment_id')
      .nullable()
      .references(SupplementMomentsTable, #id, onDelete: KeyAction.setNull)();

  /// The training day, `yyyymmdd`.
  IntColumn get day => integer()();

  /// When you took it; null for one you skipped.
  IntColumn get takenAt => integer().named('taken_at').nullable()();
  BoolColumn get skipped => boolean().withDefault(const Constant(false))();
  RealColumn get amount => real()();
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {id};
}

/// A food you eat: your own, or one taken over from Open Food Facts. Its
/// values are per 100 g; a macro that is null is not known, which is not
/// the same as none (DECISIONS 320).
@DataClassName('FoodRow')
class FoodsTable extends Table {
  @override
  String get tableName => 'foods';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get brand => text().nullable()();

  /// EAN-13 or EAN-8 as text, leading zeros kept; null for none.
  TextColumn get barcode => text().nullable().unique()();

  RealColumn get kcal100g => real().named('kcal_100g')();
  RealColumn get protein100g => real().named('protein_100g').nullable()();
  RealColumn get carbs100g => real().named('carbs_100g').nullable()();
  RealColumn get fat100g => real().named('fat_100g').nullable()();
  RealColumn get fiber100g => real().named('fiber_100g').nullable()();

  /// One portion: "1 boterham" of 35 g. Both null for none.
  RealColumn get servingGrams => real().named('serving_grams').nullable()();
  TextColumn get servingName => text().named('serving_name').nullable()();

  /// `own` or `off` (Open Food Facts); stays `off` after you change it.
  TextColumn get source => text().withDefault(const Constant('own'))();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();

  /// Out of the lists, but still found by its barcode.
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column> get primaryKey => {id};
}

/// One thing eaten on one training day, at one meal. It carries its own
/// values, and for a food the food's values per 100 g as they were, so
/// changing the amount later needs nothing else (DECISIONS 321).
@DataClassName('FoodEntryRow')
@TableIndex(name: 'idx_food_entries_day', columns: {#day})
class FoodEntriesTable extends Table {
  @override
  String get tableName => 'food_entries';

  TextColumn get id => text()();

  /// The training day, `yyyymmdd`.
  IntColumn get day => integer()();

  /// `breakfast`, `lunch`, `dinner` or `snack`.
  TextColumn get meal => text()();

  /// The food it came from; null for a quick one, and once that food is
  /// gone, so the history stays.
  TextColumn get foodId => text()
      .named('food_id')
      .nullable()
      .references(FoodsTable, #id, onDelete: KeyAction.setNull)();
  TextColumn get name => text()();

  /// `food`, `quick`, `photo` or `coach`.
  TextColumn get source => text()();

  /// How much; null for a quick one.
  RealColumn get grams => real().nullable()();

  /// The values per 100 g when it was logged; null for a quick one.
  RealColumn get kcal100g => real().named('kcal_100g').nullable()();
  RealColumn get protein100g => real().named('protein_100g').nullable()();
  RealColumn get carbs100g => real().named('carbs_100g').nullable()();
  RealColumn get fat100g => real().named('fat_100g').nullable()();

  /// What this entry adds up to; a null macro is not known.
  RealColumn get kcal => real()();
  RealColumn get protein => real().nullable()();
  RealColumn get carbs => real().nullable()();
  RealColumn get fat => real().nullable()();
  IntColumn get createdAt => integer().named('created_at')();

  /// The decimal client record version. Health Connect uses the entry id
  /// itself as the client record id.
  TextColumn get healthId => text().named('health_id').nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// A combination you eat often, logged in one go (DECISIONS 330).
@DataClassName('FoodMealRow')
class FoodMealsTable extends Table {
  @override
  String get tableName => 'food_meals';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column> get primaryKey => {id};
}

/// One part of a meal, carrying its values as an entry does.
@DataClassName('FoodMealItemRow')
@TableIndex(name: 'idx_food_meal_items_meal', columns: {#mealId})
class FoodMealItemsTable extends Table {
  @override
  String get tableName => 'food_meal_items';

  TextColumn get id => text()();
  TextColumn get mealId => text()
      .named('meal_id')
      .references(FoodMealsTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get foodId => text()
      .named('food_id')
      .nullable()
      .references(FoodsTable, #id, onDelete: KeyAction.setNull)();
  TextColumn get name => text()();
  RealColumn get grams => real().nullable()();
  RealColumn get kcal100g => real().named('kcal_100g').nullable()();
  RealColumn get protein100g => real().named('protein_100g').nullable()();
  RealColumn get carbs100g => real().named('carbs_100g').nullable()();
  RealColumn get fat100g => real().named('fat_100g').nullable()();
  RealColumn get kcal => real()();
  RealColumn get protein => real().nullable()();
  RealColumn get carbs => real().nullable()();
  RealColumn get fat => real().nullable()();
  IntColumn get sortOrder => integer().named('sort_order')();

  @override
  Set<Column> get primaryKey => {id};
}

/// Water drunk on one training day, in ml.
@DataClassName('WaterDayRow')
class WaterDaysTable extends Table {
  @override
  String get tableName => 'water_days';

  /// The training day, `yyyymmdd`.
  IntColumn get day => integer()();
  IntColumn get ml => integer()();
  IntColumn get updatedAt => integer().named('updated_at')();

  @override
  Set<Column> get primaryKey => {day};
}

/// An entry still to be written to or taken out of Health Connect: kept
/// before the entry itself changes, so a failure or a closed app loses
/// nothing (DECISIONS 330).
@DataClassName('NutritionHealthQueueRow')
class NutritionHealthQueueTable extends Table {
  @override
  String get tableName => 'nutrition_health_queue';

  /// The entry's id, which is also its client record id in Health Connect.
  TextColumn get entryId => text().named('entry_id')();

  /// `upsert` or `delete`.
  TextColumn get op => text()();

  /// Epoch microseconds, advanced on replacement to identify in-flight work.
  IntColumn get createdAt => integer().named('created_at')();

  @override
  Set<Column> get primaryKey => {entryId};
}
