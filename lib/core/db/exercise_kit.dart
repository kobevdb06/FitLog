import '../formatting/formatters.dart';
import 'dao/exercises_dao.dart' show kitOfCategory;
import 'enums.dart';
import 'models.dart';

/// What a piece of kit is called on the screen: once, and short enough for a
/// tile.
String kitLabel(String kit) => switch (kit.toLowerCase()) {
  'ez-stang' => 'EZ-stang',
  'lichaamsgewicht' => 'Eigen gewicht',
  'weerstandsbanden' => 'Banden',
  _ => Formatters.capitalised(kit),
};

/// The kinds of exercise that say more than which kit you use.
final exerciseKinds = [
  for (final category in ExerciseCategory.values)
    if (!kitOfCategory.containsKey(category)) category,
];

/// The kit everyone has, in the order you meet it.
const _firstKit = [
  'halterstang',
  'dumbbells',
  'kabel',
  'machine',
  'lichaamsgewicht',
];

/// [names] in the order of the tiles: the kit everyone has, the rest by name,
/// and what fits nowhere else at the end.
List<String> kitInOrder(List<String> names) => [
  for (final first in _firstKit)
    names.firstWhere(
      (name) => name.toLowerCase() == first,
      orElse: () => first,
    ),
  for (final name in names)
    if (!_firstKit.contains(name.toLowerCase()) &&
        name.toLowerCase() != 'overig')
      name,
  for (final name in names)
    if (name.toLowerCase() == 'overig') name,
];

/// How an exercise is done: with which kit, and what a set of it asks for.
///
/// One question on the screen, two columns in the database (DECISIONS 397).
class ExerciseHow {
  const ExerciseHow(this.category, this.equipment);

  /// What follows from the tiles: a [kind] of its own decides what a set
  /// asks, and otherwise the [kit] does.
  factory ExerciseHow.chosen({String? kit, CategoryChoice? kind}) =>
      ExerciseHow(
        kind ?? CategoryChoice(_categoryOf(kit ?? 'lichaamsgewicht')),
        kit,
      );

  final CategoryChoice category;
  final String? equipment;

  /// The kit that is chosen, also when only the category says so.
  String? get kit => equipment ?? kitOfCategory[category.base];

  /// The kind that is chosen, or null when it is only about the kit.
  CategoryChoice? get kind =>
      category.isOwn || !kitOfCategory.containsKey(category.base)
      ? category
      : null;

  /// `Halterstang`, `Eigen gewicht, op tijd`: every word once.
  String get label {
    final kind = this.kind;
    final kit = equipment?.trim() ?? '';
    final named = kit.isNotEmpty && kit.toLowerCase() != 'overig';
    if (kind == null) {
      return kitLabel(named ? kit : kitOfCategory[category.base]!);
    }
    if (!named || kit.toLowerCase() == kind.label.toLowerCase()) {
      return kind.label;
    }
    return '${kitLabel(kit)}, '
        '${kind.isOwn ? kind.label : kind.label.toLowerCase()}';
  }

  /// The same behind another word: `borst, halterstang`.
  String get inline {
    final text = label;
    final abbreviation =
        text.length > 1 &&
        text[1] == text[1].toUpperCase() &&
        text[1] != text[1].toLowerCase();
    return abbreviation ? text : text[0].toLowerCase() + text.substring(1);
  }

  /// How a set with [kit] is written down. Kit you named yourself counts as a
  /// weight in your hand.
  static ExerciseCategory _categoryOf(String kit) =>
      switch (kit.toLowerCase()) {
        'halterstang' || 'ez-stang' => ExerciseCategory.barbell,
        'kabel' || 'weerstandsbanden' => ExerciseCategory.cable,
        'machine' => ExerciseCategory.machine,
        'lichaamsgewicht' ||
        'fitnessbal' ||
        'foamroller' ||
        'overig' => ExerciseCategory.bodyweight,
        _ => ExerciseCategory.dumbbell,
      };

  @override
  bool operator ==(Object other) =>
      other is ExerciseHow &&
      other.category == category &&
      other.equipment == equipment;

  @override
  int get hashCode => Object.hash(category, equipment);
}
