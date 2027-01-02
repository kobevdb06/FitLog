/// Every path in the app, in one place, so no screen has to spell one out.
library;

abstract final class Routes {
  static const gate = '/';
  static const onboarding = '/onboarding';
  static const lock = '/lock';
  static const recovery = '/lock/herstel';
  static const failure = '/probleem';

  /// The keys are gone while the data is not (DECISIONS 241).
  static const keysLost = '/sleutel-weg';

  /// The keys are here while the data is not.
  static const databaseMissing = '/gegevens-weg';

  // Supplements, over the tabs: from Profiel, Start and a notification.
  static const supplements = '/supplementen';
  static const supplementNew = '/supplementen/nieuw';
  static String supplementDetail(String id) => '/supplementen/$id';
  static String supplementEdit(String id) => '/supplementen/$id/bewerken';

  // Nutrition, over the tabs: from Profiel and Start, only with it on
  // (DECISIONS 320). `?dag=yyyymmdd` opens another day.
  static const nutrition = '/voeding';
  static String nutritionDay(int day) => '/voeding?dag=$day';

  /// Adding to [day] at [meal] (its wire name).
  static String nutritionAdd(int day, String meal) =>
      '/voeding/toevoegen?dag=$day&maaltijd=$meal';

  /// Log voeding, on a tab: `zoek` (the default), `barcode` or `foto`
  /// (DECISIONS 328).
  static String nutritionLog(int day, String meal, {String tab = 'zoek'}) =>
      '/voeding/toevoegen?dag=$day&maaltijd=$meal&tab=$tab';
  static const nutritionFoodNew = '/voeding/product/nieuw';

  /// The intake: your details, and your targets worked out (DECISIONS 327).
  static const nutritionIntake = '/voeding/intake';

  /// The settings of Voeding from Vandaag's gear: under Vandaag, not under
  /// Profiel, since a page of another tab pushed from Vandaag gave a blank
  /// screen (DECISIONS 338).
  static const nutritionSettings = '/voeding/instellingen';

  /// A photo of a plate, handed over as `extra` (scaled bytes).
  /// With [scan] the estimate starts by itself: *Scan* was tapped already.
  static String nutritionPhoto(int day, String meal, {bool scan = false}) =>
      '/voeding/foto?dag=$day&maaltijd=$meal${scan ? '&scan=1' : ''}';
  static String nutritionFoodNewWith({String? barcode, String? name}) => Uri(
    path: nutritionFoodNew,
    queryParameters: {'barcode': ?barcode, 'naam': ?name},
  ).toString();
  static String nutritionFood(String id) => '/voeding/product/$id';

  // Tabs
  static const dashboard = '/start';
  static const train = '/trainen';
  static const progress = '/voortgang';
  static const profile = '/profiel';

  // Train
  static const routineNew = '/trainen/routine/nieuw';
  static String routineDetail(String id) => '/trainen/routine/$id';
  static String routineEdit(String id) => '/trainen/routine/$id/bewerken';

  // Exercises
  static const exercises = '/oefeningen';
  static const exerciseNew = '/oefeningen/nieuw';
  static String exerciseDetail(String id) => '/oefeningen/$id';

  /// The same, opened on its charts.
  static String exerciseCharts(String id) => '/oefeningen/$id?tab=grafieken';

  // Workout
  static const workout = '/workout';
  static const restTimer = '/workout/rust';
  static String workoutSummary(String id) => '/workout/$id/samenvatting';

  // Cardio, over the tabs (DECISIONS 384).
  static const cardioSetup = '/cardio/toestellen';
  static String cardioMachine(String id) => '/cardio/toestel/$id';
  static String cardioMachineEdit(String id) => '/cardio/toestel/$id/aanpassen';
  static String cardioStart(String id) => '/cardio/toestel/$id/start';
  static const cardioRunning = '/cardio/bezig';
  static const cardioCourse = '/cardio/bezig/verloop';
  static const cardioEnd = '/cardio/bezig/einde';
  static String cardioDetail(String id) => '/cardio/sessie/$id';
  static String cardioNumbers(String id) => '/cardio/sessie/$id/cijfers';
  static String cardioSummary(String id) => '/cardio/sessie/$id/samenvatting';

  // History
  static const history = '/voortgang/geschiedenis';
  static String workoutDetail(String id) => '/voortgang/geschiedenis/$id';

  /// The same page, over the tabs: for a page that lies over them itself,
  /// such as an exercise. The tabs cannot be laid on top a second time.
  static String workoutLookBack(String id) => '/training/$id';
  static String workoutEdit(String id) =>
      '/voortgang/geschiedenis/$id/bewerken';
  static String workoutAdd({String? routineId}) =>
      '/voortgang/geschiedenis/nieuw'
      '${routineId == null ? '' : '?routine=$routineId'}';

  // Progress
  static const health = '/voortgang/gezondheid';

  /// Sessions with their heart rate, a week at a time. Under Gezondheid, in
  /// the Voortgang branch, like the session detail it opens.
  static const heartRateWeeks = '/voortgang/gezondheid/trainingen';
  static const measurements = '/voortgang/metingen';
  static const photos = '/voortgang/fotos';
  static const photoCompare = '/voortgang/fotos/vergelijken';

  /// Which pictures to put next to each other, as ids in the address.
  ///
  /// In the query rather than handed over as an object, so the screen survives
  /// Android rebuilding the app underneath it with the same comparison open.
  static String photoCompareOf(Iterable<String> photoIds) =>
      '$photoCompare?fotos=${photoIds.join(',')}';
  static const records = '/voortgang/records';

  /// How far each muscle is, and where to say how it feels.
  ///
  /// At the root, not under Voortgang: the Start tab opens it too, and one
  /// branch cannot push a route that lives in another. Not to be confused with
  /// [recovery], which is getting back into a locked app.
  static const muscleRecovery = '/herstel';

  /// Connecting Health Connect. At the root, like Herstel: it is opened from
  /// the settings and from the sleep part of the recovery screen.
  static const healthConnect = '/health-connect';

  /// Every night, a week at a time. At the root as well: Herstel and
  /// Gezondheid both open it.
  static const sleepWeeks = '/slaap';

  /// The night from the screen of this phone (DECISIONS 405). At the root:
  /// Herstel and the settings both open it.
  static const phoneSleep = '/slaap-gsm';

  /// Every morning report, a week at a time. Opened from Herstel.
  static const reportWeeks = '/rapporten';

  /// Steps per day, a week at a time. At the root: the Start tab's block
  /// and Gezondheid both open it.
  static const stepsWeeks = '/stappen';

  /// Overzicht, on the week. At the root: Voortgang and the
  /// Sunday notification both open it.
  static const weekReview = '/week';

  /// Overzicht on the month, or on the one of the day given.
  static const monthReview = '/maand';
  static String monthReviewOf(DateTime month) =>
      '/maand?start=${month.year}-${month.month}-1';

  /// Overzicht on the year.
  static const yearReview = '/jaar';
  static String yearReviewOf(int year) => '/jaar?start=$year-1-1';

  /// The week, opened on the one from [start].
  static String weekReviewOf(DateTime start) =>
      '/week?start=${start.year}-${start.month}-${start.day}';

  // Profile and settings
  static const settings = '/profiel/instellingen';
  static const settingsCatalogue = '/profiel/instellingen/catalogus';

  /// Reachable from anywhere, because the coach screen has a button to it
  /// and that screen is a tab of its own. A route that lives inside the
  /// Profiel branch cannot be pushed from another branch: you get an empty
  /// page, which is exactly what happened.
  static const settingsCoach = '/coach/instellingen';

  /// What the coach remembers. At the root for the same reason: the panel
  /// in the chat has a way to it.
  static const coachMemory = '/coach/geheugen';

  /// Geplande prompts: what the coach is asked at a moment, and one of them.
  /// At the root for the same reason as the coach's settings.
  static const coachPrompts = '/coach/prompts';
  static String coachPrompt(String moment) => '/coach/prompts/$moment';

  /// Switching the coach on: what it is, fetching a key, pasting it. At the
  /// root for the same reason as the coach's settings; the chat sends a
  /// refused key here too, straight to the paste step.
  static const coachKey = '/coach/sleutel';
  static const coachKeyPaste = '/coach/sleutel?stap=plakken';

  /// A new schema: the form the coach starts from. At the root, because
  /// Trainen and the coach's panel both lead to it.
  static const planNew = '/schema/nieuw';

  /// The chat, as the fourth tab. Only there once there is a key.
  static const chat = '/chat';
  static const settingsTraining = '/profiel/instellingen/training';
  static const settingsDeload = '/profiel/instellingen/training/deload';
  static const settingsPulleys = '/profiel/instellingen/training/katrollen';
  static const settingsNotifications = '/profiel/instellingen/meldingen';

  /// The same page at the root, for a page that lies over the tabs itself:
  /// Health Connect. The tabs cannot be laid on top a second time.
  static const notificationSettings = '/meldingen';
  static const settingsRecovery = '/profiel/instellingen/herstel';
  static const settingsNutrition = '/profiel/instellingen/voeding';
  static const settingsDisplay = '/profiel/instellingen/weergave';
  static const settingsSecurity = '/profiel/instellingen/beveiliging';
  static const settingsBackup = '/profiel/instellingen/backup';
  static const settingsAbout = '/profiel/instellingen/over';

  /// What is new in every version, and the tour (DECISIONS 406).
  static const news = '/profiel/instellingen/nieuw';

  /// An example the tour shows, over the tabs.
  static String tourExample(String id) => '/rondleiding/$id';
}
