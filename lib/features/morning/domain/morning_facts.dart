/// What a morning report says: the night, its score, the heart readings and
/// the muscles still recovering - worked out by the app, never by the coach.
///
/// The coach only puts it in words. Every number in a report comes from
/// here, so a report without a coach says the same things, just plainer.
library;

import '../../../core/calc/recovery.dart';
import '../../../core/calc/sleep_score.dart';
import '../../../core/db/database.dart';
import '../../readiness/domain/training_check.dart';

/// How long after its session a ready muscle is still worth naming: the same
/// window the recovery screen asks about.
const Duration kReportRecentWindow = Duration(hours: 96);

class MorningNight {
  const MorningNight({
    required this.fellAsleepAt,
    required this.wokeAt,
    required this.fromWatch,
    this.lightMinutes,
    this.remMinutes,
    this.deepMinutes,
  });

  final DateTime fellAsleepAt;
  final DateTime wokeAt;
  final bool fromWatch;
  final int? lightMinutes;
  final int? remMinutes;
  final int? deepMinutes;

  Duration get length => wokeAt.difference(fellAsleepAt);
}

class MuscleLeft {
  const MuscleLeft({required this.muscle, required this.left});

  final String muscle;
  final Duration left;
}

/// What the check before the session of the day said, that morning.
class MorningCheck {
  const MorningCheck({
    required this.session,
    required this.verdict,
    this.reasons = const [],
    this.instead,
    this.noneReady = false,
  });

  factory MorningCheck.of(TodayCheck today) => MorningCheck(
    session: today.lead.routineName,
    verdict: today.lead.verdict,
    reasons: today.lead.reasons,
    instead: today.instead?.routineName,
    noneReady: today.noneReady,
  );

  factory MorningCheck.fromJson(Map<String, Object?> json) => MorningCheck(
    session: json['session']! as String,
    verdict: CheckVerdict.values.firstWhere(
      (v) => v.name == json['verdict'],
      orElse: () => CheckVerdict.ready,
    ),
    reasons: [for (final r in (json['reasons'] as List? ?? const [])) '$r'],
    instead: json['instead'] as String?,
    noneReady: json['noneReady'] == true,
  );

  /// The session Vandaag led with.
  final String session;
  final CheckVerdict verdict;

  /// What stood against it, in words.
  final List<String> reasons;

  /// The session of the week to do instead, when it had better wait.
  final String? instead;

  /// It had better wait, and so did every other session of the week.
  final bool noneReady;

  Map<String, Object?> toJson() => {
    'session': session,
    'verdict': verdict.name,
    'reasons': reasons,
    'instead': ?instead,
    if (noneReady) 'noneReady': true,
  };

  Map<String, Object?> forCoach() => {
    'sessie': session,
    'oordeel': switch (verdict) {
      CheckVerdict.ready => 'klaar',
      CheckVerdict.note => 'gaan, met één sein',
      CheckVerdict.wait => 'beter wachten',
    },
    if (reasons.isNotEmpty) 'seinen': reasons,
    'in_de_plaats': ?instead,
    if (noneReady) 'geen_sessie_van_de_week_klaar': true,
  };

  /// The report's sentence about it.
  String get sentence {
    final why = reasons.join(', ');
    return switch (verdict) {
      CheckVerdict.ready => 'Voor $session: klaar.',
      CheckVerdict.note => 'Voor $session: één sein, $why. Je kan gaan.',
      CheckVerdict.wait when instead != null =>
        '$session kan beter wachten: $why. Doe vandaag $instead.',
      CheckVerdict.wait when noneReady =>
        '$session kan beter wachten: $why. Geen sessie van deze week is '
            'vandaag klaar: een rustdag, of lichter.',
      CheckVerdict.wait =>
        '$session kan beter wachten: $why. Of doe het lichter.',
    };
  }
}

/// What you ate yesterday against your targets, for the morning report
/// (DECISIONS 325). Targets are today's: they have no history.
class MorningNutrition {
  const MorningNutrition({
    required this.kcal,
    required this.protein,
    this.proteinMissing = 0,
    this.targetKcal,
    this.targetProtein,
    this.trained = false,
  });

  final double kcal;
  final double protein;

  /// Entries without protein: above 0, [protein] is a lower bound.
  final int proteinMissing;
  final double? targetKcal;
  final double? targetProtein;

  /// Yesterday had a finished workout (DECISIONS 331).
  final bool trained;

  /// On a training day with less than 80 % of the protein target: "Gisteren
  /// 98 g eiwit op een trainingsdag; je doel is 150 g." Only when every
  /// entry knew its protein, so it is never a lower bound (DECISIONS 331).
  String? get proteinNudge {
    final target = targetProtein;
    if (!trained || target == null || target <= 0 || proteinMissing > 0) {
      return null;
    }
    if (protein >= target * 0.8) return null;
    return 'Gisteren ${protein.round()} g eiwit op een trainingsdag; je doel '
        'is ${target.round()} g.';
  }

  /// A lower bound is rounded down, so it never says more than is known.
  String get _protein => proteinMissing > 0
      ? '≥ ${protein.floor()} g eiwit'
      : '${protein.round()} g eiwit';

  /// "Gisteren: 2180 / 2400 kcal, 140 g eiwit."
  String get sentence =>
      'Gisteren: ${kcal.round()}'
      '${targetKcal == null ? '' : ' / ${targetKcal!.round()}'} kcal, '
      '$_protein'
      '${targetProtein == null ? '' : ' (doel ${targetProtein!.round()} g)'}.';

  Map<String, Object?> toJson() => {
    'kcal': kcal,
    'protein': protein,
    'proteinMissing': proteinMissing,
    'targetKcal': ?targetKcal,
    'targetProtein': ?targetProtein,
    if (trained) 'trained': true,
  };

  static MorningNutrition? fromJson(Object? json) {
    if (json is! Map) return null;
    final kcal = json['kcal'];
    final protein = json['protein'];
    if (kcal is! num || protein is! num) return null;
    return MorningNutrition(
      kcal: kcal.toDouble(),
      protein: protein.toDouble(),
      proteinMissing: (json['proteinMissing'] as num?)?.toInt() ?? 0,
      targetKcal: (json['targetKcal'] as num?)?.toDouble(),
      targetProtein: (json['targetProtein'] as num?)?.toDouble(),
      trained: json['trained'] == true,
    );
  }

  Map<String, Object?> forCoach() => {
    'kcal': kcal.round(),
    'eiwit_g': protein.round(),
    if (proteinMissing > 0) 'regels_zonder_eiwit': proteinMissing,
    'doel_kcal': ?targetKcal?.round(),
    'doel_eiwit_g': ?targetProtein?.round(),
  };
}

class MorningFacts {
  const MorningFacts({
    required this.day,
    this.night,
    this.score,
    this.hrvDrop,
    this.restingHrRise,
    this.recovering = const [],
    this.ready = const [],
    this.check,
    this.supplements = const [],
    this.nutrition,
  });

  /// What you ate yesterday; null with nutrition off or nothing logged.
  final MorningNutrition? nutrition;

  /// Midnight at the start of the morning this is about.
  final DateTime day;

  /// The night that ended this morning, if there is one.
  final MorningNight? night;

  /// Its score, 0 to 100, when there is a night.
  final int? score;

  /// This morning against your usual: HRV below it as a share, resting heart
  /// rate above it in beats. Null without a watch or without a usual.
  final double? hrvDrop;
  final double? restingHrRise;

  /// Still recovering, the longest to go first.
  final List<MuscleLeft> recovering;

  /// Trained in the last few days and ready again.
  final List<String> ready;

  /// The check before the session of the day, when there was one.
  final MorningCheck? check;

  /// What is still to take today: "Creatine 5 g om 08:00", "Eiwitshake
  /// 1 schep na je workout" (DECISIONS 317).
  final List<String> supplements;

  MorningFacts withSupplements(List<String> supplements) => MorningFacts(
    day: day,
    night: night,
    score: score,
    hrvDrop: hrvDrop,
    restingHrRise: restingHrRise,
    recovering: recovering,
    ready: ready,
    check: check,
    supplements: supplements,
    nutrition: nutrition,
  );

  MorningFacts withNutrition(MorningNutrition? nutrition) => MorningFacts(
    day: day,
    night: night,
    score: score,
    hrvDrop: hrvDrop,
    restingHrRise: restingHrRise,
    recovering: recovering,
    ready: ready,
    check: check,
    supplements: supplements,
    nutrition: nutrition,
  );

  Map<String, Object?> toJson() => {
    'day': day.millisecondsSinceEpoch,
    if (night case final n?)
      'night': {
        'asleep': n.fellAsleepAt.millisecondsSinceEpoch,
        'woke': n.wokeAt.millisecondsSinceEpoch,
        'watch': n.fromWatch,
        'light': ?n.lightMinutes,
        'rem': ?n.remMinutes,
        'deep': ?n.deepMinutes,
      },
    'score': ?score,
    'hrvDrop': ?hrvDrop,
    'restingHrRise': ?restingHrRise,
    'recovering': [
      for (final m in recovering)
        {'muscle': m.muscle, 'minutes': m.left.inMinutes},
    ],
    'ready': ready,
    if (check case final check?) 'check': check.toJson(),
    if (supplements.isNotEmpty) 'supplements': supplements,
    if (nutrition case final n?) 'nutrition': n.toJson(),
  };

  factory MorningFacts.fromJson(Map<String, Object?> json) {
    DateTime at(Object? millis) =>
        DateTime.fromMillisecondsSinceEpoch((millis! as num).toInt());
    final night = json['night'] as Map<String, Object?>?;
    return MorningFacts(
      day: at(json['day']),
      night: night == null
          ? null
          : MorningNight(
              fellAsleepAt: at(night['asleep']),
              wokeAt: at(night['woke']),
              fromWatch: night['watch'] == true,
              lightMinutes: (night['light'] as num?)?.toInt(),
              remMinutes: (night['rem'] as num?)?.toInt(),
              deepMinutes: (night['deep'] as num?)?.toInt(),
            ),
      score: (json['score'] as num?)?.toInt(),
      hrvDrop: (json['hrvDrop'] as num?)?.toDouble(),
      restingHrRise: (json['restingHrRise'] as num?)?.toDouble(),
      recovering: [
        for (final m in (json['recovering'] as List? ?? const []))
          MuscleLeft(
            muscle: (m as Map)['muscle'] as String,
            left: Duration(minutes: (m['minutes'] as num).toInt()),
          ),
      ],
      ready: [for (final m in (json['ready'] as List? ?? const [])) '$m'],
      check: switch (json['check']) {
        final Map<String, Object?> check => MorningCheck.fromJson(check),
        _ => null,
      },
      supplements: [
        for (final s in (json['supplements'] as List? ?? const [])) '$s',
      ],
      nutrition: MorningNutrition.fromJson(json['nutrition']),
    );
  }

  /// What the coach is given: the same facts, in words a model reads
  /// without a legend. Local times, rounded numbers, nothing else; the
  /// supplements only with [supplements], which takes the health switch,
  /// and what you ate only with [nutrition], which takes nutrition on as
  /// well (DECISIONS 325).
  Map<String, Object?> forCoach({
    bool supplements = false,
    bool nutrition = false,
  }) {
    String clock(DateTime at) =>
        '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
    return {
      'datum':
          '${day.year}-${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}',
      if (night case final n?)
        'nacht': {
          'in_slaap': clock(n.fellAsleepAt),
          'wakker': clock(n.wokeAt),
          'minuten': n.length.inMinutes,
          'licht_min': ?n.lightMinutes,
          'rem_min': ?n.remMinutes,
          'diep_min': ?n.deepMinutes,
        }
      else
        'nacht': 'onbekend',
      'slaapscore': ?score,
      if (hrvDrop case final drop?)
        'hrv_tegenover_gewoon_pct': -(drop * 100).round(),
      if (restingHrRise case final rise?)
        'rusthartslag_tegenover_gewoon': rise.round(),
      'herstellen_nog': [
        for (final m in recovering)
          {'spiergroep': m.muscle, 'uren': _hours(m.left)},
      ],
      'klaar': ready,
      if (check case final check?) 'check_voor_training': check.forCoach(),
      if (supplements && this.supplements.isNotEmpty)
        'supplementen_vandaag': this.supplements,
      if (nutrition)
        if (this.nutrition case final n?) 'voeding_gisteren': n.forCoach(),
    };
  }
}

int _hours(Duration left) => (left.inMinutes / 60).ceil();

/// Works the facts out for the morning of [now].
MorningFacts buildMorningFacts({
  required DateTime now,
  required List<SleepEntryRow> nights,
  required List<VitalsDay> vitals,
  required List<RecoveryEstimate> estimates,
  TodayCheck? check,
}) {
  final day = DateTime(now.year, now.month, now.day);

  SleepEntryRow? last;
  for (final row in nights) {
    final woke = DateTime.fromMillisecondsSinceEpoch(row.wokeAt);
    if (DateTime(woke.year, woke.month, woke.day) == day) last = row;
  }

  final morning = morningAgainstUsual(day, vitals);
  int? score;
  if (last != null) {
    score = sleepScore(
      asleep: Duration(milliseconds: last.wokeAt - last.fellAsleepAt),
      deepMinutes: last.deepMinutes,
      remMinutes: last.remMinutes,
      hrvDrop: morning.hrvDrop,
      restingHrRise: morning.restingHrRise,
    ).value;
  }

  final recovering = [
    for (final e in estimates)
      if (!e.isReadyAt(now))
        MuscleLeft(muscle: e.muscle, left: e.remainingAt(now)),
  ]..sort((a, b) => b.left.compareTo(a.left));
  final ready = [
    for (final e in estimates)
      if (e.isReadyAt(now) && now.difference(e.trainedAt) < kReportRecentWindow)
        e.muscle,
  ];

  return MorningFacts(
    day: day,
    night: last == null
        ? null
        : MorningNight(
            fellAsleepAt: DateTime.fromMillisecondsSinceEpoch(
              last.fellAsleepAt,
            ),
            wokeAt: DateTime.fromMillisecondsSinceEpoch(last.wokeAt),
            fromWatch: last.source != null && last.source != kPhoneNight,
            lightMinutes: last.lightMinutes,
            remMinutes: last.remMinutes,
            deepMinutes: last.deepMinutes,
          ),
    score: score,
    hrvDrop: morning.hrvDrop,
    restingHrRise: morning.restingHrRise,
    recovering: recovering,
    ready: ready,
    check: check == null ? null : MorningCheck.of(check),
  );
}

/// The report in plain sentences, for when there is no coach - and as the
/// notification's text when there is no coach text.
String morningSummary(MorningFacts facts) {
  String length(Duration d) {
    final minutes = d.inMinutes.remainder(60);
    return minutes == 0 ? '${d.inHours} u' : '${d.inHours} u $minutes';
  }

  final lines = <String>[];
  if (facts.night case final night?) {
    lines.add('Je sliep ${length(night.length)}, slaapscore ${facts.score}.');
  } else {
    lines.add('Van vannacht is er geen nacht bekend.');
  }

  final heart = [
    if (facts.hrvDrop case final drop? when drop > kHrvDropNoEffect)
      'je HRV ligt ${(drop * 100).round()}% onder je gewone',
    if (facts.restingHrRise case final rise? when rise > kRestingHrRiseNoEffect)
      'je rusthartslag ligt ${rise.round()} slagen hoger dan gewoonlijk',
  ];
  if (heart.isNotEmpty) {
    final sentence = heart.join(' en ');
    lines.add('${sentence[0].toUpperCase()}${sentence.substring(1)}.');
  }

  if (facts.recovering.isEmpty) {
    lines.add(
      facts.ready.isEmpty
          ? 'Geen spiergroep in herstel.'
          : 'Alles is hersteld: ${facts.ready.join(', ')}.',
    );
  } else {
    lines.add(
      'Nog in herstel: ${[for (final m in facts.recovering) '${m.muscle} (nog ${_hours(m.left)} u)'].join(', ')}.',
    );
    if (facts.ready.isNotEmpty) {
      lines.add('Klaar: ${facts.ready.join(', ')}.');
    }
  }
  if (facts.check case final check?) lines.add(check.sentence);
  if (facts.supplements.isNotEmpty) {
    lines.add('Vandaag nog: ${facts.supplements.join(', ')}.');
  }
  if (facts.nutrition case final n?) {
    lines.add(n.sentence);
    if (n.proteinNudge case final nudge?) lines.add(nudge);
  }
  return lines.join(' ');
}

/// The report's one-line title, for the notification.
String morningTitle(MorningFacts facts) => facts.score == null
    ? 'Ochtendrapport'
    : 'Ochtendrapport, slaapscore ${facts.score}';
