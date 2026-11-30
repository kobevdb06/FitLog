part of 'coach_tools.dart';

/// The supplements, as the coach reads them, offers them and ticks them off
/// (DECISIONS 317). Seeing them takes the same switch as your health data;
/// offering a new one does not, as it shows nothing of what is there.
abstract final class _SupplementTools {
  /// What needs the switch: everything that shows what you take.
  static const Set<String> shared = {
    'supplements',
    'propose_supplement_change',
    'log_supplement',
  };

  static const Set<String> names = {
    'supplements',
    'propose_supplement',
    'propose_supplement_change',
    'log_supplement',
  };

  static const Map<String, Object?> _moments = {
    'type': 'array',
    'description':
        'Wanneer. Elk moment: at "UU:MM" of after_workout true; amount als '
        'het anders is dan dose; days zoals ["ma","wo","vr"], zonder: '
        'elke dag.',
    'items': {
      'type': 'object',
      'properties': {
        'at': {'type': 'string'},
        'after_workout': {'type': 'boolean'},
        'amount': {'type': 'number'},
        'days': {
          'type': 'array',
          'items': {'type': 'string'},
        },
      },
    },
  };

  static const Map<String, Object?> _fields = {
    'name': {'type': 'string'},
    'unit': {
      'type': 'string',
      'enum': [
        'g',
        'mg',
        'ug',
        'ie',
        'ml',
        'capsule',
        'tablet',
        'scoop',
        'drop',
      ],
    },
    'dose': {'type': 'number', 'description': 'Hoeveel per moment.'},
    'with_food': {
      'type': 'string',
      'enum': ['food', 'empty', 'any'],
      'description': 'Bij het eten, nuchter, of maakt niet uit.',
    },
    'moments': _moments,
    'stock': {
      'type': 'number',
      'description': 'Wat de gebruiker nog heeft, in unit.',
    },
    'last_day': {
      'type': 'string',
      'description': 'Laatste dag, JJJJ-MM-DD; leeg: geen einde.',
    },
    'note': {'type': 'string'},
    'reason': {'type': 'string', 'description': 'Waarom, in één korte zin.'},
  };

  static List<Map<String, Object?>> definitions({required bool health}) => [
    if (health)
      {
        'name': 'supplements',
        'description':
            'De supplementen van de gebruiker: dosis, momenten, voorraad, '
            'hoe trouw de laatste 30 dagen, en wat vandaag nog open staat.',
        'input_schema': {'type': 'object', 'properties': <String, Object?>{}},
      },
    {
      'name': 'propose_supplement',
      'description':
          'Stel een supplement voor: een kaart met Toevoegen en Aanpassen. '
          'Bewaart zelf niets. Een per supplement. Ook als de gebruiker '
          'vraagt wat hij zou nemen: dosis erbij. Bij medicatie, '
          'zwangerschap of klachten: eerst een arts of apotheker.',
      'input_schema': {
        'type': 'object',
        'properties': _fields,
        'required': ['name', 'unit', 'dose', 'moments'],
      },
    },
    if (health) ...[
      {
        'name': 'propose_supplement_change',
        'description':
            'Stel een wijziging voor aan een supplement uit supplements: een '
            'kaart met Toepassen. Geef alleen wat verandert; moments '
            'vervangt alle momenten. paused pauzeert of hervat.',
        'input_schema': {
          'type': 'object',
          'properties': {
            'supplement_id': {'type': 'string'},
            ..._fields,
            'paused': {'type': 'boolean'},
          },
          'required': ['supplement_id'],
        },
      },
      {
        'name': 'log_supplement',
        'description':
            'Vink een dosis van vandaag af als de gebruiker zegt dat hij ze '
            'nam (of skipped: bewust niet). Zonder moment_id: het eerste '
            'moment dat nog open staat. at: "UU:MM", zonder: nu.',
        'input_schema': {
          'type': 'object',
          'properties': {
            'supplement_id': {'type': 'string'},
            'moment_id': {'type': 'string'},
            'amount': {'type': 'number'},
            'at': {'type': 'string'},
            'skipped': {'type': 'boolean'},
          },
          'required': ['supplement_id'],
        },
      },
    ],
  ];
}

extension _SupplementLookups on CoachTools {
  Future<List<Supplement>> _loadSupplements() async => assembleSupplements(
    await db.supplementsDao.supplements(),
    await db.supplementsDao.moments(),
  );

  Future<CoachLookup> _supplements() async {
    final supplements = await _loadSupplements();
    if (supplements.isEmpty) {
      return CoachLookup(
        json: jsonEncode({
          'supplementen': const [],
          'opmerking': 'nog geen supplementen ingesteld',
        }),
        summary: 'je supplementen: nog geen',
      );
    }
    final now = DateTime.now();
    final today = dayKey(trainingDay(now));
    final intakes = await db.supplementsDao.intakes(
      from: addDays(today, -29),
      to: today,
    );
    final starts = await db.supplementsDao.workoutStarts(
      DateTime(now.year, now.month, now.day - 31),
    );
    final trained = {
      for (final start in starts)
        dayKey(trainingDay(DateTime.fromMillisecondsSinceEpoch(start))),
    };
    final perWeek = trained.where((d) => d >= addDays(today, -27)).length / 4;
    final groups = dosesOn(
      today,
      supplements,
      intakes,
      trained: trained.contains(today),
    );

    String? clock(int? millis) {
      if (millis == null) return null;
      final at = DateTime.fromMillisecondsSinceEpoch(millis);
      return clockLabel(at.hour * 60 + at.minute);
    }

    return CoachLookup(
      json: jsonEncode({
        'vandaag': _iso(today),
        'supplementen': [
          for (final supplement in supplements)
            () {
              final faith = Faithfulness.of(
                supplement,
                today: today,
                intakes: intakes,
                trainedDays: trained,
              );
              final row = supplement.row;
              return {
                'id': supplement.id,
                'naam': supplement.name,
                'eenheid': supplement.unit.wire,
                'bij_eten': supplement.withFood.wire,
                'momenten': [
                  for (final m in supplement.moments)
                    {
                      'id': m.id,
                      'wanneer': momentLabel(m),
                      'hoeveel': m.amount,
                    },
                ],
                'voorraad': ?row.stock,
                'dagen_voorraad': ?daysLeft(
                  supplement,
                  workoutsPerWeek: perWeek,
                ),
                if (row.lastDay case final last?) 'laatste_dag': _iso(last),
                if (row.paused) 'gepauzeerd': true,
                'notitie': ?_text(row.note),
                'laatste_30_dagen': {
                  'alles_genomen': faith.taken,
                  'van_dagen': faith.counted,
                  'reeks': faith.streak,
                },
                'vandaag': [
                  for (final group in groups)
                    for (final dose in group.doses)
                      if (dose.supplement.id == supplement.id)
                        {
                          'moment_id': dose.moment.id,
                          'wanneer': momentLabel(dose.moment),
                          'status': dose.taken
                              ? 'genomen'
                              : dose.skipped
                              ? 'overgeslagen'
                              : 'open',
                          'om': ?clock(dose.intake?.takenAt),
                        },
                ],
              };
            }(),
        ],
      }),
      summary: supplements.length == 1
          ? 'je supplement'
          : 'je ${supplements.length} supplementen',
    );
  }

  /// The moments of [input], or an error; ids kept from [existing] where a
  /// moment stays what it was, so its history stays with it.
  (List<ProposedMoment>?, String?) _readMoments(
    Object? raw, {
    required double? dose,
    List<SupplementMomentRow> existing = const [],
  }) {
    if (raw is! List || raw.isEmpty) return (null, 'moments ontbreekt');
    const days = ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'];
    final unused = [...existing];
    final moments = <ProposedMoment>[];
    for (final item in raw) {
      if (item is! Map) return (null, 'een moment is geen object');
      final after = item['after_workout'] == true;
      int? minute;
      var weekdays = 0x7F;
      if (!after) {
        final at = RegExp(r'^(\d{1,2}):(\d{2})$')
            .firstMatch('${item['at'] ?? ''}'.trim());
        final hour = at == null ? null : int.parse(at.group(1)!);
        final min = at == null ? null : int.parse(at.group(2)!);
        if (hour == null || min == null || hour > 23 || min > 59) {
          return (null, 'at moet UU:MM zijn, of after_workout true');
        }
        minute = hour * 60 + min;
        if (item['days'] case final List<Object?> asked when asked.isNotEmpty) {
          weekdays = 0;
          for (final day in asked) {
            final index = days.indexOf('$day'.trim().toLowerCase());
            if (index < 0) return (null, 'days kent alleen ${days.join(',')}');
            weekdays |= 1 << index;
          }
        }
      }
      // Kept: the same kind at the same hour, else the same kind at all.
      SupplementMomentRow? keep;
      for (final m in unused) {
        final kind = MomentKind.fromWire(m.kind);
        if (after ? kind == MomentKind.afterWorkout : m.minuteOfDay == minute) {
          keep = m;
          break;
        }
      }
      keep ??= unused
          .where(
            (m) =>
                (MomentKind.fromWire(m.kind) == MomentKind.afterWorkout) ==
                after,
          )
          .firstOrNull;
      if (keep != null) unused.remove(keep);
      // Unsaid, a kept moment keeps its amount.
      final amount = _number(item['amount']) ?? dose ?? keep?.amount;
      if (amount == null || amount <= 0) {
        return (null, 'een moment zonder hoeveelheid; geef dose of amount');
      }
      moments.add(
        ProposedMoment(
          id: keep?.id,
          afterWorkout: after,
          minute: minute,
          amount: amount,
          weekdays: weekdays,
        ),
      );
    }
    return (moments, null);
  }

  /// `yyyymmdd` from "JJJJ-MM-DD"; null for empty, an error for anything
  /// else.
  (int?, String?) _readDay(Object? raw) {
    final text = _text(raw);
    if (text == null) return (null, null);
    final day = DateTime.tryParse(text);
    if (day == null) return (null, 'last_day is geen datum; JJJJ-MM-DD');
    return (dayKey(day), null);
  }

  Future<CoachLookup> _proposeSupplement(Map<String, Object?> input) async {
    CoachLookup wrong(String error) => CoachLookup(
      json: jsonEncode({'ok': false, 'error': error}),
      summary: 'een voorstel voor een supplement',
    );
    final name = _text(input['name']);
    if (name == null) return wrong('name ontbreekt');
    final unitWire = _text(input['unit']);
    final unit = SupplementUnit.values
        .where((u) => u.wire == unitWire)
        .firstOrNull;
    if (unit == null) return wrong('unit is niet een van de toegelaten');
    final (moments, error) = _readMoments(
      input['moments'],
      dose: _number(input['dose']),
    );
    if (error != null) return wrong(error);
    final (lastDay, dayError) = _readDay(input['last_day']);
    if (dayError != null) return wrong(dayError);
    final stock = _number(input['stock']);

    final proposal = SupplementProposal(
      name: name,
      unit: unit,
      withFood: WithFood.fromWire(_text(input['with_food'])),
      moments: moments!,
      stock: stock != null && stock > 0 ? stock : null,
      lastDay: lastDay,
      note: _text(input['note']),
      reason: _text(input['reason']),
    );
    return CoachLookup(
      json: jsonEncode({
        'ok': true,
        'shown_to_user': true,
        'kaart': '${proposal.name}: ${proposal.summary}',
        'note': 'De gebruiker ziet een kaart met Toevoegen en Aanpassen.',
      }),
      summary: 'een voorstel: ${proposal.name}',
      proposal: CoachProposal.ofSupplement(proposal),
    );
  }

  Future<CoachLookup> _proposeSupplementChange(
    Map<String, Object?> input,
  ) async {
    CoachLookup wrong(String error) => CoachLookup(
      json: jsonEncode({'ok': false, 'error': error}),
      summary: 'een voorstel om een supplement aan te passen',
    );
    final id = _text(input['supplement_id']);
    final supplement = (await _loadSupplements())
        .where((s) => s.id == id)
        .firstOrNull;
    if (supplement == null) return wrong('geen supplement met dat id');

    final unitWire = _text(input['unit']);
    final unit = unitWire == null
        ? supplement.unit
        : SupplementUnit.values.where((u) => u.wire == unitWire).firstOrNull;
    if (unit == null) return wrong('unit is niet een van de toegelaten');

    final List<ProposedMoment> moments;
    if (input.containsKey('moments')) {
      final (read, error) = _readMoments(
        input['moments'],
        dose: _number(input['dose']),
        existing: supplement.moments,
      );
      if (error != null) return wrong(error);
      moments = read!;
    } else {
      final dose = _number(input['dose']);
      moments = [
        for (final m in supplement.moments)
          ProposedMoment(
            id: m.id,
            afterWorkout:
                MomentKind.fromWire(m.kind) == MomentKind.afterWorkout,
            minute: m.minuteOfDay,
            amount: dose ?? m.amount,
            weekdays: m.weekdays,
          ),
      ];
    }

    int? lastDay = supplement.row.lastDay;
    if (input.containsKey('last_day')) {
      final (day, error) = _readDay(input['last_day']);
      if (error != null) return wrong(error);
      lastDay = day;
    }
    final stock = input.containsKey('stock')
        ? _number(input['stock'])
        : supplement.row.stock;
    final paused = input['paused'] is bool ? input['paused']! as bool : null;

    final after = SupplementProposal(
      name: _text(input['name']) ?? supplement.name,
      unit: unit,
      withFood: input.containsKey('with_food')
          ? WithFood.fromWire(_text(input['with_food']))
          : supplement.withFood,
      moments: moments,
      stock: stock != null && stock > 0 ? stock : null,
      lastDay: lastDay,
      note: input.containsKey('note')
          ? _text(input['note'])
          : supplement.row.note,
    );
    final before = [
      supplement.summary,
      if (supplement.row.paused) 'gepauzeerd',
    ].join(' · ');
    final changed =
        after.summary != supplement.summary ||
        after.name != supplement.name ||
        after.stock != supplement.row.stock ||
        after.lastDay != supplement.row.lastDay ||
        after.note != supplement.row.note ||
        (paused != null && paused != supplement.row.paused);
    if (!changed) return wrong('dit verandert niets aan het supplement');

    final card = SupplementChangeProposal(
      supplementId: supplement.id,
      before: before,
      after: after,
      paused: paused == supplement.row.paused ? null : paused,
      reason: _text(input['reason']),
    );
    return CoachLookup(
      json: jsonEncode({
        'ok': true,
        'shown_to_user': true,
        'kaart': '${after.name}: ${after.summary}',
        'note': 'De gebruiker ziet een kaart met Toepassen.',
      }),
      summary: 'een voorstel om ${supplement.name} aan te passen',
      proposal: CoachProposal.ofSupplement(card),
    );
  }

  Future<CoachLookup> _logSupplement(Map<String, Object?> input) async {
    CoachLookup wrong(String error) => CoachLookup(
      json: jsonEncode({'ok': false, 'error': error}),
      summary: 'een supplement afvinken',
    );
    final id = _text(input['supplement_id']);
    final supplement = (await _loadSupplements())
        .where((s) => s.id == id)
        .firstOrNull;
    if (supplement == null) return wrong('geen supplement met dat id');
    if (supplement.moments.isEmpty) {
      return wrong('dit supplement heeft geen moment');
    }

    final now = DateTime.now();
    final today = dayKey(trainingDay(now));
    final intakes = await db.supplementsDao.intakes(from: today, to: today);
    bool settled(SupplementMomentRow m) =>
        intakes.any((i) => i.momentId == m.id);

    final SupplementMomentRow moment;
    if (_text(input['moment_id']) case final asked?) {
      final found = supplement.moments.where((m) => m.id == asked).firstOrNull;
      if (found == null) return wrong('geen moment met dat id');
      moment = found;
    } else {
      final trainedToday = (await db.supplementsDao.workoutStarts(
        trainingDay(now),
      )).isNotEmpty;
      final due = supplement.dueOn(today, trained: trainedToday);
      final open = due.where((m) => !settled(m)).toList()
        ..sort((a, b) => dayOrder(a).compareTo(dayOrder(b)));
      if (open.isNotEmpty) {
        moment = open.first;
      } else if (due.isNotEmpty) {
        return wrong('alles van vandaag is al afgevinkt');
      } else {
        // Not on today's list, taken all the same: it is noted.
        moment = supplement.moments.first;
      }
    }

    var at = now;
    if (_text(input['at']) case final asked?) {
      final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(asked);
      final hour = match == null ? null : int.parse(match.group(1)!);
      final min = match == null ? null : int.parse(match.group(2)!);
      if (hour == null || min == null || hour > 23 || min > 59) {
        return wrong('at moet UU:MM zijn');
      }
      final date = dayOf(today);
      at = DateTime(
        date.year,
        date.month,
        date.day + (hour < kDayStartHour ? 1 : 0),
        hour,
        min,
      );
      if (at.isAfter(now.add(const Duration(minutes: 5)))) {
        return wrong('at ligt in de toekomst');
      }
    }
    final skipped = input['skipped'] == true;
    final amount = _number(input['amount']) ?? moment.amount;
    if (amount <= 0) return wrong('amount moet boven nul zijn');

    if (skipped) {
      await db.supplementsDao.skip(
        supplementId: supplement.id,
        momentId: moment.id,
        day: today,
        amount: amount,
      );
    } else {
      await db.supplementsDao.take(
        supplementId: supplement.id,
        momentId: moment.id,
        day: today,
        amount: amount,
        at: at,
      );
    }
    final text = skipped
        ? 'overgeslagen'
        : '${supplement.unit.amount(amount)} om '
              '${clockLabel(at.hour * 60 + at.minute)}';
    return CoachLookup(
      json: jsonEncode({
        'ok': true,
        'afgevinkt': '${supplement.name}: $text (${momentLabel(moment)})',
        'note': 'Gebeurd; de gebruiker ziet een kaart met Ongedaan maken.',
      }),
      summary: skipped
          ? '${supplement.name} overgeslagen'
          : '${supplement.name} afgevinkt',
      proposal: CoachProposal.ofSupplement(
        SupplementLog(
          supplementId: supplement.id,
          momentId: moment.id,
          day: today,
          name: supplement.name,
          text: text,
          skipped: skipped,
        ),
        appliedId: supplement.id,
      ),
    );
  }

  static String _iso(int day) {
    final date = dayOf(day);
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}
