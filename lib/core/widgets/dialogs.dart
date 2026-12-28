import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../calc/muscle_groups.dart';
import '../calc/rpe.dart';
import '../calc/schedule.dart';
import '../db/database.dart';
import '../db/models.dart';
import '../formatting/formatters.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'ask_sheet.dart';
import 'common.dart';
import 'drop_line.dart';
import 'muscle_figure.dart';
import 'photo_image.dart';
import '../theme/app_motion.dart';

/// Yes/no confirmation. Returns true only when the user actually confirms.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Bevestigen',
  String cancelLabel = 'Annuleren',
  bool destructive = false,
}) async {
  final result = await ask<bool>(
    context,
    builder: (context) => AskSheet(
      title: title,
      message: message,
      answers: [
        AskButton(
          confirmLabel,
          weight: destructive ? AskWeight.danger : AskWeight.main,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        AskButton(
          cancelLabel,
          weight: AskWeight.plain,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// A single line of text input.
///
/// [problem] says what is wrong with an answer, under the field and without
/// closing: a mistake is said where you made it (DECISIONS 358).
Future<String?> promptForText(
  BuildContext context, {
  required String title,
  String? initialValue,
  String? hintText,
  String confirmLabel = 'Opslaan',
  int maxLines = 1,
  int? maxLength,
  TextCapitalization capitalization = TextCapitalization.sentences,
  TextInputType? keyboardType,
  String? Function(String value)? problem,
}) {
  return showDialog<String>(
    animationStyle: AppMotion.popup,
    context: context,
    builder: (context) => _TextPrompt(
      title: title,
      initialValue: initialValue,
      hintText: hintText,
      confirmLabel: confirmLabel,
      maxLines: maxLines,
      maxLength: maxLength,
      capitalization: capitalization,
      keyboardType: keyboardType,
      problem: problem,
    ),
  );
}

/// The dialog owns its controller, because the dialog outlives the answer.
///
/// Disposing it right after the await looked right and was not: the route is
/// still fading out and rebuilds the field a few more times, each one reaching
/// into a controller that is already gone.
class _TextPrompt extends StatefulWidget {
  const _TextPrompt({
    required this.title,
    required this.initialValue,
    required this.hintText,
    required this.confirmLabel,
    required this.maxLines,
    required this.maxLength,
    required this.capitalization,
    required this.keyboardType,
    required this.problem,
  });

  final String title;
  final String? initialValue;
  final String? hintText;
  final String confirmLabel;
  final int maxLines;

  /// Shows a count and stops the typing there, so nothing is cut later
  /// without being seen.
  final int? maxLength;
  final TextCapitalization capitalization;
  final TextInputType? keyboardType;
  final String? Function(String value)? problem;

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  String? _problem;

  void _done() {
    final problem = widget.problem?.call(_controller.text);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.of(context).pop(_controller.text);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: widget.maxLines,
        maxLength: widget.maxLength,
        textCapitalization: widget.capitalization,
        keyboardType: widget.keyboardType,
        decoration: InputDecoration(
          hintText: widget.hintText,
          error: _problem == null ? null : FieldError(_problem!),
        ),
        onChanged: (_) {
          if (_problem != null) setState(() => _problem = null);
        },
        onSubmitted: widget.maxLines == 1 ? (_) => _done() : null,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuleren'),
        ),
        FilledButton(onPressed: _done, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

/// A failure with a sentence worth showing, thrown by whoever fills the pair.
///
/// The dialog lives in core and must not know what a coach is; this is the
/// one thing it needs from it.
class CoachDialogError implements Exception {
  const CoachDialogError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Two descriptions at once, because they only mean something as a pair.
///
/// Returns start and end as they were left, or null when the user backed out.
Future<(String, String)?> promptForPair(
  BuildContext context, {
  required String title,
  required String note,
  required String start,
  required String end,
  String confirmLabel = 'Tekenen',
  int? maxLength,
  Future<(String, String)> Function()? onWrite,
  String writeLabel = 'Laat de coach schrijven',
}) {
  return showDialog<(String, String)>(
    animationStyle: AppMotion.popup,
    context: context,
    builder: (context) => _PairPrompt(
      title: title,
      note: note,
      start: start,
      end: end,
      confirmLabel: confirmLabel,
      maxLength: maxLength,
      onWrite: onWrite,
      writeLabel: writeLabel,
    ),
  );
}

class _PairPrompt extends StatefulWidget {
  const _PairPrompt({
    required this.title,
    required this.note,
    required this.start,
    required this.end,
    required this.confirmLabel,
    required this.maxLength,
    required this.onWrite,
    required this.writeLabel,
  });

  final String title;
  final String note;
  final String start;
  final String end;
  final String confirmLabel;

  /// Shows a count on both fields and stops the typing there.
  final int? maxLength;

  /// Fills both fields for you, when there is someone who can write them.
  final Future<(String, String)> Function()? onWrite;
  final String writeLabel;

  @override
  State<_PairPrompt> createState() => _PairPromptState();
}

class _PairPromptState extends State<_PairPrompt> {
  late final _start = TextEditingController(text: widget.start);
  late final _end = TextEditingController(text: widget.end);
  bool _writing = false;
  String? _error;

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  Future<void> _write() async {
    setState(() {
      _writing = true;
      _error = null;
    });
    try {
      final (start, end) = await widget.onWrite!();
      if (!mounted) return;
      _start.text = start;
      _end.text = end;
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _error = error is CoachDialogError
              ? error.message
              : 'Dat is niet gelukt.',
        );
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.note,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _start,
              maxLines: 3,
              maxLength: widget.maxLength,
              textCapitalization: TextCapitalization.none,
              decoration: const InputDecoration(labelText: 'Startpositie'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _end,
              maxLines: 3,
              maxLength: widget.maxLength,
              textCapitalization: TextCapitalization.none,
              decoration: const InputDecoration(labelText: 'Eindpositie'),
            ),
            if (widget.onWrite != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _writing ? null : _write,
                  icon: _writing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome, size: 18),
                  label: Text(widget.writeLabel),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuleren'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((_start.text, _end.text)),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// The last gate before something irreversible: the user has to type a word.
Future<bool> confirmByTyping(
  BuildContext context, {
  required String title,
  required String message,
  required String word,
}) async {
  final result = await ask<bool>(
    context,
    builder: (context) =>
        _TypeToConfirmDialog(title: title, message: message, word: word),
  );
  return result ?? false;
}

class _TypeToConfirmDialog extends StatefulWidget {
  const _TypeToConfirmDialog({
    required this.title,
    required this.message,
    required this.word,
  });

  final String title;
  final String message;
  final String word;

  @override
  State<_TypeToConfirmDialog> createState() => _TypeToConfirmDialogState();
}

class _TypeToConfirmDialogState extends State<_TypeToConfirmDialog> {
  final _controller = TextEditingController();
  bool _matches = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AskSheet(
      title: widget.title,
      message: widget.message,
      answers: [
        AskButton(
          'Definitief wissen',
          weight: AskWeight.danger,
          onPressed: _matches ? () => Navigator.of(context).pop(true) : null,
        ),
        AskButton(
          'Annuleren',
          weight: AskWeight.plain,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: TextField(
          controller: _controller,
          autofocus: true,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(hintText: widget.word),
          onChanged: (value) => setState(
            () => _matches = value.trim().toUpperCase() == widget.word,
          ),
        ),
      ),
    );
  }
}

/// A bottom sheet with the app's standard padding and a title: large, and as
/// far in as loose text, when the sheet is a small page of its own rather
/// than a list to pick from.
///
/// What [footer] makes stays at the bottom, under what scrolls.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  WidgetBuilder? footer,
  bool isScrollControlled = true,
  bool large = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    // Over the whole screen: in a tab, the bar of a running workout floated
    // over the sheet (DECISIONS 362).
    useRootNavigator: true,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    builder: (context) {
      final heading = Padding(
        padding: EdgeInsets.fromLTRB(
          large ? AppSpacing.xl : AppSpacing.lg,
          0,
          large ? AppSpacing.xl : AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Text(
          title,
          style: large
              ? Theme.of(context).textTheme.headlineSmall
              : Theme.of(context).textTheme.titleMedium,
        ),
      );
      // Clear of the bar Android draws over the bottom of the screen.
      final end = SizedBox(
        height: AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
      );
      Widget column(List<Widget> children) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: footer == null
            ? SingleChildScrollView(
                child: column([heading, builder(context), end]),
              )
            : column([
                heading,
                Flexible(child: SingleChildScrollView(child: builder(context))),
                footer(context),
                end,
              ]),
      );
    },
  );
}

/// What is wrong with a field, right under it.
class FieldError extends StatelessWidget {
  const FieldError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colour = AppColors.dangerOf(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.error_outline, size: 18, color: colour),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colour),
          ),
        ),
      ],
    );
  }
}

/// The set type picker.
///
/// Reached by tapping the set number, which is the primary route, and by
/// long-pressing it, which keeps working for people who learned that first.
/// With [onDelete], the sheet also has a way to delete the set: without a
/// swipe, which goes too easily next to the cells you tap (DECISIONS 280).
///
/// [name] is what the set is called: `Set 3`. A drop is no kind of set but
/// something that hangs from one, so it stands apart, with [onAddDrop]; of a
/// drop itself you can only make a set, or take it away (DECISIONS 382).
Future<SetType?> pickSetType(
  BuildContext context, {
  required SetType current,
  required String name,
  VoidCallback? onAddDrop,
  VoidCallback? onDelete,
}) {
  final isDrop = current == SetType.drop;
  return showAppSheet<SetType>(
    context: context,
    title: name,
    builder: (context) {
      final accent = AppColors.accentOf(context);
      final danger = AppColors.dangerOf(context);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final type in const [
            SetType.normal,
            SetType.warmup,
            SetType.failure,
          ])
            if (!isDrop || type == SetType.normal)
              ListTile(
                leading: SizedBox(
                  width: 28,
                  child: Text(
                    type.marker ?? '1',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: setTypeColor(context, type),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                title: Text(type.label),
                subtitle: Text(
                  isDrop
                      ? 'Los van de set erboven, met een eigen nummer'
                      : setTypeDescription(type),
                ),
                selected: type == current,
                trailing: type == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(context).pop(type),
              ),
          if (onAddDrop != null || onDelete != null) const Divider(height: 1),
          // Nothing hangs from a warm-up.
          if (onAddDrop != null && !isDrop && current != SetType.warmup)
            ListTile(
              leading: const SizedBox(
                width: 28,
                height: 24,
                child: DropLine(first: true, rowHeight: 28, stem: 8),
              ),
              title: Text('Drop toevoegen', style: TextStyle(color: accent)),
              subtitle: Text(setTypeDescription(SetType.drop)),
              onTap: () {
                Navigator.of(context).pop();
                onAddDrop();
              },
            ),
          if (onDelete != null)
            ListTile(
              leading: SizedBox(
                width: 28,
                child: Icon(Icons.delete_outline, color: danger),
              ),
              title: Text(
                isDrop ? 'Drop verwijderen' : 'Set verwijderen',
                style: TextStyle(color: danger),
              ),
              onTap: () {
                Navigator.of(context).pop();
                onDelete();
              },
            ),
        ],
      );
    },
  );
}

/// Picks how an exercise is done, which decides what a set asks you for.
///
/// [options] is the built-in eight followed by the categories the user named
/// themselves; one of your own says underneath it which of the eight it counts
/// as, because that is what decides the columns you will be filling in.
Future<CategoryChoice?> pickExerciseCategory(
  BuildContext context, {
  required CategoryChoice current,
  required List<CategoryChoice> options,
  VoidCallback? onAddNew,
}) {
  return showAppSheet<CategoryChoice>(
    context: context,
    title: 'Hoe doe je deze oefening?',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final choice in options)
          ListTile(
            leading: Icon(exerciseCategoryIcon(choice.base)),
            title: Text(choice.label),
            subtitle: Text(
              choice.isOwn
                  ? 'Van jezelf, rekent als ${choice.base.label.toLowerCase()}'
                  : exerciseCategoryDescription(choice.base),
            ),
            selected: choice == current,
            onTap: () => Navigator.of(context).pop(choice),
          ),
        // Right here rather than only in the settings: you notice a category
        // is missing while you are making the exercise that needs it.
        if (onAddNew != null) ...[
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('Nieuwe categorie'),
            onTap: () {
              Navigator.of(context).pop();
              onAddNew();
            },
          ),
        ],
      ],
    ),
  );
}

/// Which of the built-in categories a new category of your own counts as.
Future<ExerciseCategory?> pickCategoryBase(BuildContext context) {
  return showAppSheet<ExerciseCategory>(
    context: context,
    title: 'Waarmee reken je mee?',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final category in ExerciseCategory.values)
          ListTile(
            leading: Icon(exerciseCategoryIcon(category)),
            title: Text(category.label),
            subtitle: Text(exerciseCategoryDescription(category)),
            onTap: () => Navigator.of(context).pop(category),
          ),
      ],
    ),
  );
}

/// What you are about to measure.
///
/// A sheet rather than a dropdown: twelve entries in a Material dropdown is a
/// grey slab over the page in a style the app uses nowhere else, and it sits
/// right above two fields that already open a sheet when you tap them.
///
/// [unitLabel] comes from the caller because the unit follows your settings:
/// the same weight is kg for one person and lb for the next.
Future<MeasurementType?> pickMeasurementType(
  BuildContext context, {
  required MeasurementType current,
  required String Function(MeasurementType) unitLabel,
}) {
  return showAppSheet<MeasurementType>(
    context: context,
    title: 'Wat wil je meten?',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final type in MeasurementType.values)
          ListTile(
            title: Text(type.label),
            trailing: Text(
              unitLabel(type),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            selected: type == current,
            onTap: () => Navigator.of(context).pop(type),
          ),
      ],
    ),
  );
}

/// A picture for each kind of exercise.
///
/// Material has exactly one gym glyph and it is a dumbbell, so only half of
/// these are portraits of the equipment. The rest say what the thing does -
/// something that holds you up, a clock, a runner - which is what you are
/// choosing between anyway.
IconData exerciseCategoryIcon(ExerciseCategory category) => switch (category) {
  // A bar with weight spaced along it, which is as close as this set gets.
  ExerciseCategory.barbell => Icons.linear_scale,
  ExerciseCategory.dumbbell => Icons.fitness_center,
  ExerciseCategory.machine => Icons.precision_manufacturing,
  ExerciseCategory.cable => Icons.cable,
  ExerciseCategory.bodyweight => Icons.sports_gymnastics,
  ExerciseCategory.assistedBodyweight => Icons.support,
  ExerciseCategory.duration => Icons.timer_outlined,
  ExerciseCategory.cardio => Icons.directions_run,
};

/// Which muscle an exercise works hardest.
///
/// Taken together the way you look for an exercise, each with the part of the
/// body it is in; the ones you added yourself have no picture.
Future<String?> pickMuscle(
  BuildContext context, {
  required String? current,
  required List<String> muscles,
  String title = 'Welke spier werkt het hardst?',
  VoidCallback? onAddNew,
}) {
  return showAppSheet<String>(
    context: context,
    title: title,
    large: true,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in MuscleGroup.values)
          if (group.of(muscles).where(muscles.contains).toList()
              case final inGroup when inGroup.isNotEmpty) ...[
            // One muscle needs no name above it that says the same.
            if (inGroup.length > 1 || group == MuscleGroup.other)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.md,
                  AppSpacing.xl,
                  AppSpacing.xs,
                ),
                child: Text(
                  group == MuscleGroup.other ? 'Zelf toegevoegd' : group.label,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            for (final muscle in inGroup)
              ListTile(
                leading: MusclePicture(muscle: muscle),
                title: Text(Formatters.muscle(muscle)),
                selected: muscle == current,
                onTap: () => Navigator.of(context).pop(muscle),
              ),
          ],
        // Right here rather than only in the settings: you notice a group is
        // missing while you are making the exercise that needs it.
        if (onAddNew != null) ...[
          const Divider(height: 1),
          ListTile(
            leading: const SizedBox(width: 60, child: Icon(Icons.add)),
            title: const Text('Nieuwe spiergroep'),
            onTap: () {
              Navigator.of(context).pop();
              onAddNew();
            },
          ),
        ],
      ],
    ),
  );
}

/// Which kit an exercise needs, or none at all.
Future<({String? name})?> pickEquipment(
  BuildContext context, {
  required String? current,
  required List<String> equipment,
  VoidCallback? onAddNew,
}) {
  return showAppSheet<({String? name})>(
    context: context,
    title: 'Waarmee doe je deze oefening?',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const SizedBox(width: 32, child: Icon(Icons.block)),
          title: const Text('Geen materiaal'),
          selected: current == null,
          onTap: () => Navigator.of(context).pop((name: null)),
        ),
        for (final kit in equipment)
          ListTile(
            leading: const SizedBox(
              width: 32,
              child: Icon(Icons.fitness_center_outlined),
            ),
            title: Text(kit),
            selected: kit == current,
            onTap: () => Navigator.of(context).pop((name: kit)),
          ),
        if (onAddNew != null) ...[
          const Divider(height: 1),
          ListTile(
            leading: const SizedBox(width: 32, child: Icon(Icons.add)),
            title: const Text('Nieuw materiaal'),
            onTap: () {
              Navigator.of(context).pop();
              onAddNew();
            },
          ),
        ],
      ],
    ),
  );
}

/// One of the four answers, or none of them.
Future<Sex?> pickSex(BuildContext context, {required Sex? current}) {
  return showAppSheet<Sex>(
    context: context,
    title: 'Geslacht',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final sex in Sex.values)
          ListTile(
            title: Text(sex.label),
            selected: sex == current,
            onTap: () => Navigator.of(context).pop(sex),
          ),
      ],
    ),
  );
}

/// Which folder a routine sits in, or none at all.
///
/// The top level is a real answer rather than the absence of one, so it is the
/// first line of the sheet instead of a way to back out of it. That is also why
/// this returns a wrapper: a plain null is what you get when you close the
/// sheet without choosing, and "no folder" has to be distinguishable from it.
Future<({String? id})?> pickFolder(
  BuildContext context, {
  required String? current,
  required List<RoutineFolderRow> folders,
}) {
  return showAppSheet<({String? id})>(
    context: context,
    title: 'In welke map?',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.folder_off_outlined),
          title: const Text('Geen map'),
          selected: current == null,
          onTap: () => Navigator.of(context).pop((id: null)),
        ),
        for (final folder in folders)
          ListTile(
            leading: Icon(
              folder.isCoach
                  ? Icons.chat_bubble_outline
                  : Icons.folder_outlined,
            ),
            title: Text(folder.name),
            selected: folder.id == current,
            onTap: () => Navigator.of(context).pop((id: folder.id)),
          ),
      ],
    ),
  );
}

/// Which photo to put in this half of the comparison.
///
/// With a thumbnail on every line, because a date and a pose do not tell you
/// which picture you are about to get - and the whole screen is about looking
/// at them.
Future<String?> pickPhoto(
  BuildContext context, {
  required String current,
  required List<ProgressPhotoRow> photos,
  required File Function(String fileName) fileFor,
}) {
  return showAppSheet<String>(
    context: context,
    title: 'Welke foto?',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final photo in photos)
          ListTile(
            leading: SizedBox(
              width: 40,
              height: 52,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: photoImage(
                  fileFor(photo.fileName),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) =>
                      const MissingPhotoPlaceholder(compact: true),
                ),
              ),
            ),
            title: Text(
              Formatters.date(
                DateTime.fromMillisecondsSinceEpoch(photo.takenAt),
              ),
            ),
            subtitle: Text(PhotoPose.fromWire(photo.pose).label),
            selected: photo.id == current,
            onTap: () => Navigator.of(context).pop(photo.id),
          ),
      ],
    ),
  );
}

/// Front, side or back.
Future<PhotoPose?> pickPose(BuildContext context, {PhotoPose? current}) {
  return showAppSheet<PhotoPose>(
    context: context,
    title: 'Welke pose?',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final pose in PhotoPose.values)
          ListTile(
            title: Text(pose.label),
            selected: pose == current,
            onTap: () => Navigator.of(context).pop(pose),
          ),
      ],
    ),
  );
}

/// Which session a photograph belongs to.
///
/// "Geen workout" is the first line rather than a way to back out, for the
/// same reason the folder picker works that way: closing the sheet means
/// "never mind", and the two cannot be the same answer.
Future<({String? id})?> pickWorkoutForPhoto(
  BuildContext context, {
  required String? current,
  required List<WorkoutRow> workouts,
}) {
  return showAppSheet<({String? id})>(
    context: context,
    title: 'Bij welke workout hoort deze foto?',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.link_off_outlined),
          title: const Text('Geen workout'),
          selected: current == null,
          onTap: () => Navigator.of(context).pop((id: null)),
        ),
        for (final workout in workouts)
          ListTile(
            leading: const Icon(Icons.fitness_center_outlined),
            title: Text(workout.name),
            subtitle: Text(
              Formatters.relativeDay(
                DateTime.fromMillisecondsSinceEpoch(workout.startedAt),
              ),
            ),
            selected: workout.id == current,
            onTap: () => Navigator.of(context).pop((id: workout.id)),
          ),
      ],
    ),
  );
}

/// What a set of this kind asks you to fill in.
String exerciseCategoryDescription(ExerciseCategory category) {
  if (category.hasDistance) return 'Afstand en tijd';
  if (category.hasDuration) return 'Tijd';
  return 'Gewicht en herhalingen';
}

/// The line in a menu before what throws something away. Lighter than the one
/// on a page: a menu is lighter than a page, and there that line vanishes.
PopupMenuDivider menuLine(BuildContext context) => PopupMenuDivider(
  height: 1,
  color: Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF384255)
      : null,
);

/// The icon of a line in a menu.
const double kMenuIcon = 22;

/// One line in an overflow menu.
///
/// Every menu in the app is built from this, so they are the same height and
/// line up the same way. The icon is not decoration: a list of ten sentences
/// all starting with a verb is read word by word, and a column of icons is
/// read at a glance.
PopupMenuItem<T> menuItem<T>({
  required T value,
  required IconData icon,
  required String label,
  bool destructive = false,
}) {
  return PopupMenuItem<T>(
    value: value,
    child: Builder(
      builder: (context) {
        final colour = destructive
            ? AppColors.dangerOf(context)
            : Theme.of(context).colorScheme.onSurface;
        return Row(
          children: [
            Icon(
              icon,
              size: kMenuIcon,
              color: destructive
                  ? AppColors.dangerOf(context)
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: colour),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Asks how hard a set was, by asking what people can actually answer.
///
/// Not a number pad. "How heavy did that feel" has no anchor and nobody agrees
/// what a 7 is; "how many more could you have done" is something you counted
/// while you were doing it. The number stored is still the RPE, so nothing
/// downstream has to know the question was phrased the other way round.
///
/// Everything at or below 6 is one choice on purpose. The difference between
/// four reps in reserve and six is not something anyone can judge, and
/// offering both invents data.
Future<double?> pickRpe(BuildContext context, {required double? current}) {
  return showAppSheet<double>(
    context: context,
    title: 'Hoeveel had je er nog gekund?',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (value, reserve, note) in kRpeChoices)
          ListTile(
            leading: SizedBox(
              width: 34,
              child: Text(
                value == kMinUsableRpe ? '≤6' : '${value.round()}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            title: Text(reserve),
            subtitle: Text(note),
            selected: current == value,
            onTap: () => Navigator.of(context).pop(value),
          ),
        if (current != null) ...[
          const Divider(height: 1),
          ListTile(
            leading: const SizedBox(
              width: 34,
              child: Icon(Icons.backspace_outlined, size: 18),
            ),
            title: const Text('Geen cijfer'),
            onTap: () => Navigator.of(context).pop(kRpeCleared),
          ),
        ],
      ],
    ),
  );
}

/// What [pickRpe] returns when you choose to leave the set unscored. A plain
/// null already means "you closed the sheet without choosing".
const double kRpeCleared = -1;

/// The days a routine is planned on.
///
/// Several at once, so the sheet holds the choice until you say you are done
/// rather than closing on the first tap. Returns null when you back out, which
/// is a different answer from an empty set: that one means "no day at all".
Future<WeekdaySet?> pickWeekdays(
  BuildContext context, {
  required WeekdaySet current,
}) {
  return showAppSheet<WeekdaySet>(
    context: context,
    title: 'Op welke dagen doe je dit?',
    builder: (context) {
      var chosen = current;
      return StatefulBuilder(
        builder: (context, setState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              // The week on one line, whatever the width: the days shrink
              // a little on a narrow screen rather than Sunday wrapping
              // to a line of its own.
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = math.min(
                    _WeekdayChip.maxSize,
                    (constraints.maxWidth - 6 * AppSpacing.xs) / 7,
                  );
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (
                        var weekday = DateTime.monday;
                        weekday <= DateTime.sunday;
                        weekday++
                      )
                        _WeekdayChip(
                          weekday: weekday,
                          size: size,
                          selected: chosen.has(weekday),
                          onTap: () =>
                              setState(() => chosen = chosen.toggle(weekday)),
                        ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Text(
                chosen.isEmpty
                    ? 'Zonder dagen staat deze routine niet in je week, en '
                          'blijft je startscherm je favorieten tonen.'
                    : 'Op die dagen staat deze routine op je startscherm. '
                          'Meerdere routines op dezelfde dag mag.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(chosen),
                child: const Text('Klaar'),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _WeekdayChip extends StatelessWidget {
  const _WeekdayChip({
    required this.weekday,
    required this.size,
    required this.selected,
    required this.onTap,
  });

  /// As large as a day gets, where there is room for it.
  static const double maxSize = 42;

  final int weekday;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 48 high to hit, the circle as it was: a day was 42 on a narrow phone
    // (DECISIONS 292).
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: size,
        height: math.max(size, 48),
        child: Center(
          child: SizedBox(
            width: size,
            height: size,
            child: Material(
              color: selected
                  ? scheme.onSurface
                  : scheme.surfaceContainerHighest,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Center(
                  // Two letters always fit: on the narrowest screen with the
                  // largest text they get a size smaller, never cut.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      Formatters.weekdayShort(weekday),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: selected
                            ? Theme.of(context).scaffoldBackgroundColor
                            : scheme.onSurfaceVariant,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The choices, hardest first. The third field says what the effort is about
/// and never what it feels like: people readily confuse heavy with painful,
/// and a label that says "zwaar" invites them to score a sore elbow.
const List<(double, String, String)> kRpeChoices = [
  (10, 'Geen enkele meer', 'De laatste rep was de laatste'),
  (9, 'Nog 1 rep', 'Eén in reserve'),
  (8, 'Nog 2 reps', 'Twee in reserve'),
  (7, 'Nog 3 reps', 'Drie in reserve'),
  (kMinUsableRpe, 'Nog veel', 'Vier of meer - niet nader te schatten'),
];

/// The colour the SET column uses per type.
Color setTypeColor(BuildContext context, SetType type) => switch (type) {
  // Muted: a warm-up is not the work, and should not draw the eye.
  SetType.warmup => Theme.of(context).colorScheme.onSurfaceVariant,
  SetType.normal => Theme.of(context).colorScheme.onSurface,
  SetType.drop => AppColors.accentOf(context),
  SetType.failure => AppColors.recordOf(context),
};

String setTypeDescription(SetType type) => switch (type) {
  SetType.warmup => 'Telt niet mee',
  SetType.normal => 'Telt mee voor je volume en records',
  SetType.drop => 'Direct verder met minder gewicht',
  SetType.failure => 'RPE staat dan op 10',
};

/// A time picker that is 24 hours throughout, like the rest of the app.
///
/// Flutter draws the dial from the language - Dutch, so 24 hours - but checks
/// a typed hour against the phone's own clock setting. On a phone set to AM
/// and PM that refused "23" while the dial showed 23. The app is Dutch-only,
/// so the picker is told outright that it is 24 hours.
Future<TimeOfDay?> showDayTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String? helpText,
}) => showTimePicker(
  context: context,
  initialTime: initialTime,
  helpText: helpText,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
    child: child!,
  ),
);
