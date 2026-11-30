import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'paths.dart';

/// "Genomen" tapped in a supplement reminder: which reminder, and when.
///
/// The reminder is for an hour of a training day; the app finds which doses
/// that was once the database is open.
class SupplementTick {
  const SupplementTick({
    required this.day,
    required this.minute,
    required this.at,
  });

  /// The training day, `yyyymmdd`.
  final int day;

  /// The hour of the reminder, in minutes after midnight.
  final int minute;
  final DateTime at;

  Map<String, Object> toJson() => {
    'day': day,
    'minute': minute,
    'at': at.millisecondsSinceEpoch,
  };

  static SupplementTick? fromJson(Object? json) {
    if (json is! Map) return null;
    final day = json['day'];
    final minute = json['minute'];
    final at = json['at'];
    if (day is! int || minute is! int || at is! int) return null;
    return SupplementTick(
      day: day,
      minute: minute,
      at: DateTime.fromMillisecondsSinceEpoch(at),
    );
  }
}

/// The ticks waiting for the database to open.
///
/// With a PIN the database stays shut until you open FitLog, and a
/// notification's button runs in an isolate of its own. So a tick is noted
/// here - only an hour and a moment, no names - and written into the
/// logbook the next time the app opens it (DECISIONS 315).
class PendingSupplementTicks {
  const PendingSupplementTicks(this.file);

  final File file;

  static Future<PendingSupplementTicks> resolve() async =>
      PendingSupplementTicks(
        File(
          p.join(
            (await AppPaths.resolve()).documents.path,
            'supplement-ticks.json',
          ),
        ),
      );

  Future<void> add(SupplementTick tick) async {
    final ticks = [...await read(), tick];
    await file.writeAsString(
      jsonEncode([for (final t in ticks) t.toJson()]),
      flush: true,
    );
  }

  Future<List<SupplementTick>> read() async {
    try {
      if (!await file.exists()) return const [];
      final json = jsonDecode(await file.readAsString());
      if (json is! List) return const [];
      return [for (final item in json) ?SupplementTick.fromJson(item)];
    } on Object {
      // A file cut short by a phone switched off halfway: what it held is
      // gone, and the doses are simply still open.
      return const [];
    }
  }

  Future<void> clear() async {
    try {
      if (await file.exists()) await file.delete();
    } on Object {
      // Nothing to clear.
    }
  }
}
