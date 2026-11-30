/// What the coach offers or did with your supplements, as a card in the
/// conversation (DECISIONS 317).
library;

import '../../../core/db/database.dart' show SupplementMomentDraft;
import '../../supplements/domain/supplement.dart';

/// One moment of a proposed supplement: an hour on weekdays, or after a
/// workout. [id] is the moment it keeps, for a change, so its history stays.
class ProposedMoment {
  const ProposedMoment({
    this.id,
    required this.afterWorkout,
    this.minute,
    required this.amount,
    this.weekdays = 0x7F,
  });

  final String? id;
  final bool afterWorkout;
  final int? minute;
  final double amount;
  final int weekdays;

  Map<String, Object?> toJson() => {
    'id': ?id,
    'after_workout': afterWorkout,
    'minute': ?minute,
    'amount': amount,
    'weekdays': weekdays,
  };

  static ProposedMoment? fromJson(Object? json) {
    if (json is! Map) return null;
    final amount = json['amount'];
    if (amount is! num) return null;
    return ProposedMoment(
      id: json['id'] as String?,
      afterWorkout: json['after_workout'] == true,
      minute: (json['minute'] as num?)?.toInt(),
      amount: amount.toDouble(),
      weekdays: (json['weekdays'] as num?)?.toInt() ?? 0x7F,
    );
  }
}

/// Every kind of supplement card.
sealed class SupplementCard {
  const SupplementCard();

  /// The supplement's name, for the card's title.
  String get name;

  Map<String, Object?> toJson();
}

/// A supplement as the coach would add it, or as it would be after a
/// change: everything the edit screen holds.
class SupplementProposal extends SupplementCard {
  const SupplementProposal({
    required this.name,
    required this.unit,
    required this.withFood,
    required this.moments,
    this.stock,
    this.lastDay,
    this.note,
    this.reason,
  });

  @override
  final String name;
  final SupplementUnit unit;
  final WithFood withFood;
  final List<ProposedMoment> moments;
  final double? stock;

  /// `yyyymmdd`.
  final int? lastDay;
  final String? note;

  /// Why, in one short sentence.
  final String? reason;

  /// "5 g · elke dag om 08:00 · bij het eten".
  String get summary {
    final parts = <String>[];
    final amounts = {for (final m in moments) m.amount};
    if (amounts.length == 1) parts.add(unit.amount(amounts.single));
    final when = [
      for (final m in moments)
        m.afterWorkout
            ? 'na je workout'
            : _at(
                m.minute ?? 0,
                m.weekdays,
                amounts.length == 1 ? null : unit.amount(m.amount),
              ),
    ];
    if (when.isNotEmpty) parts.add(when.join(', '));
    if (withFood != WithFood.any) parts.add(withFood.note);
    return parts.join(' · ');
  }

  static String _at(int minute, int weekdays, String? amount) {
    const short = ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'];
    final days = [
      for (var d = 0; d < 7; d++)
        if (weekdays & (1 << d) != 0) short[d],
    ];
    final when = days.length == 7
        ? 'elke dag om ${clockLabel(minute)}'
        : '${days.join(', ')} om ${clockLabel(minute)}';
    return amount == null ? when : '$amount $when';
  }

  /// The moments as the database takes them.
  List<SupplementMomentDraft> get momentDrafts => [
    for (final m in moments)
      SupplementMomentDraft(
        id: m.id,
        kind: m.afterWorkout
            ? MomentKind.afterWorkout.wire
            : MomentKind.time.wire,
        minuteOfDay: m.afterWorkout ? null : m.minute,
        amount: m.amount,
        weekdays: m.weekdays,
      ),
  ];

  /// What the edit screen opens on, for Aanpassen.
  SupplementDraft get draft => SupplementDraft(
    name: name,
    unit: unit,
    withFood: withFood,
    moments: momentDrafts,
    stock: stock,
    lastDay: lastDay,
    note: note,
  );

  @override
  Map<String, Object?> toJson() => {
    'name': name,
    'unit': unit.wire,
    'with_food': withFood.wire,
    'moments': [for (final m in moments) m.toJson()],
    'stock': ?stock,
    'last_day': ?lastDay,
    'note': ?note,
    'reason': ?reason,
  };

  static SupplementProposal? fromJson(Map<String, Object?> json) {
    final name = json['name'];
    if (name is! String) return null;
    return SupplementProposal(
      name: name,
      unit: SupplementUnit.fromWire(json['unit'] as String?),
      withFood: WithFood.fromWire(json['with_food'] as String?),
      moments: [
        for (final m in (json['moments'] as List? ?? const []))
          ?ProposedMoment.fromJson(m),
      ],
      stock: (json['stock'] as num?)?.toDouble(),
      lastDay: (json['last_day'] as num?)?.toInt(),
      note: json['note'] as String?,
      reason: json['reason'] as String?,
    );
  }
}

/// A change to one of your supplements: as it is now, and as it would be.
class SupplementChangeProposal extends SupplementCard {
  const SupplementChangeProposal({
    required this.supplementId,
    required this.before,
    required this.after,
    this.paused,
    this.reason,
  });

  final String supplementId;

  /// What it was, in one line, to show beside what it becomes.
  final String before;
  final SupplementProposal after;

  /// Paused or taken again; null to leave as it is.
  final bool? paused;
  final String? reason;

  @override
  String get name => after.name;

  @override
  Map<String, Object?> toJson() => {
    'supplement_id': supplementId,
    'before': before,
    'after': after.toJson(),
    'paused': ?paused,
    'reason': ?reason,
  };

  static SupplementChangeProposal? fromJson(Map<String, Object?> json) {
    final id = json['supplement_id'];
    final after = json['after'];
    if (id is! String || after is! Map) return null;
    final proposal = SupplementProposal.fromJson(
      after.map((k, v) => MapEntry('$k', v)),
    );
    if (proposal == null) return null;
    return SupplementChangeProposal(
      supplementId: id,
      before: '${json['before'] ?? ''}',
      after: proposal,
      paused: json['paused'] as bool?,
      reason: json['reason'] as String?,
    );
  }
}

/// A dose the coach ticked off because you said so, with the way back.
class SupplementLog extends SupplementCard {
  const SupplementLog({
    required this.supplementId,
    required this.momentId,
    required this.day,
    required this.name,
    required this.text,
    this.skipped = false,
    this.undone = false,
  });

  final String supplementId;
  final String momentId;

  /// The training day, `yyyymmdd`.
  final int day;
  @override
  final String name;

  /// "5 g om 08:10", or "overgeslagen".
  final String text;
  final bool skipped;

  /// Taken back with Ongedaan maken.
  final bool undone;

  SupplementLog undo() => SupplementLog(
    supplementId: supplementId,
    momentId: momentId,
    day: day,
    name: name,
    text: text,
    skipped: skipped,
    undone: true,
  );

  @override
  Map<String, Object?> toJson() => {
    'supplement_id': supplementId,
    'moment_id': momentId,
    'day': day,
    'name': name,
    'text': text,
    'skipped': skipped,
    'undone': undone,
  };

  static SupplementLog? fromJson(Map<String, Object?> json) {
    final id = json['supplement_id'];
    final moment = json['moment_id'];
    final day = json['day'];
    if (id is! String || moment is! String || day is! num) return null;
    return SupplementLog(
      supplementId: id,
      momentId: moment,
      day: day.toInt(),
      name: '${json['name'] ?? ''}',
      text: '${json['text'] ?? ''}',
      skipped: json['skipped'] == true,
      undone: json['undone'] == true,
    );
  }
}
