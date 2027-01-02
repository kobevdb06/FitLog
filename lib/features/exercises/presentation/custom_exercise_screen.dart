import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/util/paths.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/muscle_figure.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/formatting/formatters.dart';
import '../../chat/data/ai_client.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../../core/photos/photo_store.dart';
import 'exercise_pickers.dart';
import 'exercise_providers.dart';
import '../../../core/widgets/kit_figure.dart';
import '../../../core/widgets/photo_image.dart';
import '../../../core/widgets/fit_camera_view.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/tour_spot.dart';

/// Creating or editing an exercise the user made themselves.
class CustomExerciseScreen extends ConsumerStatefulWidget {
  const CustomExerciseScreen({super.key, this.exerciseId});

  /// Pushes the editor and returns the id of the exercise that was saved.
  static Future<String?> open(BuildContext context, {String? exerciseId}) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (context) => CustomExerciseScreen(exerciseId: exerciseId),
      ),
    );
  }

  final String? exerciseId;

  @override
  ConsumerState<CustomExerciseScreen> createState() =>
      _CustomExerciseScreenState();
}

class _CustomExerciseScreenState extends ConsumerState<CustomExerciseScreen> {
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();

  String? _primaryMuscle;
  final Set<String> _secondaryMuscles = {};
  ExerciseHow? _how;

  /// The two frames, as file names in the photo directory.
  String? _startImage;
  String? _endImage;

  /// Frames the row still points at but that this edit has replaced. They are
  /// deleted on save, never before: until then the row is unchanged and the
  /// user can still walk away from the edit.
  final List<String> _replaced = [];

  /// Which of the two frames came out of a model rather than a camera.
  ///
  /// Per slot, because the line under the name on the detail screen only says
  /// something true as long as a picture it is about is still there. Take the
  /// drawing away, or put a real photo in its place, and it has nothing left
  /// to warn about.
  final Set<_Slot> _drawn = {};

  /// What both drawings of this exercise are drawn from.
  ///
  /// The same number twice gives the same person in the same clothes, so the
  /// only difference between the two pictures is the posture - which is the
  /// one thing they are there for. Asking for a slot again that already has a
  /// drawing rolls a new one: you tapped a second time because you wanted
  /// something else.
  int? _seed;

  bool _loaded = false;
  bool _busy = false;
  String? _error;

  /// What still has to be filled in, said at the place itself.
  String? _nameError;
  String? _muscleError;
  String? _howError;
  final _nameFocus = FocusNode();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    _nameFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _prefill(ExerciseRow row) {
    if (_loaded) return;
    _loaded = true;
    _nameController.text = row.name;
    _notesController.text = row.instructions ?? '';
    _primaryMuscle = row.primaryMuscle;
    _secondaryMuscles.addAll(decodeSecondaryMuscles(row.secondaryMuscles));
    _how = row.how;
    _startImage = row.startImageFile;
    _endImage = row.endImageFile;
    if (row.imagesGenerated) {
      if (_startImage != null) _drawn.add(_Slot.start);
      if (_endImage != null) _drawn.add(_Slot.end);
    }
  }

  /// Picks one frame and puts it in [slot].
  ///
  /// The picked file is copied and processed straight away, so what the slot
  /// shows from here on is the file that will be stored - not the temporary
  /// one the picker handed over, which the system may delete at any moment.
  /// What the sheet returns when you pick "laten tekenen".
  static const Object _draw = 'draw';

  /// Draws the illustration and puts it in the slot.
  ///
  /// The name and the muscle are what it is drawn from, so both have to be
  /// filled in first - a picture of "" is a waste of your credit.
  ///
  /// You are shown the sentence before it is sent, and you can rewrite it.
  /// No fixed wording gets every exercise right: asked for an overhead
  /// triceps extension the model drew someone doing a pull-up, and the word
  /// that caused it was "bar". Whoever knows the exercise can take that word
  /// out; the app cannot.
  Future<void> _drawFrame(_Slot slot) async {
    final name = _nameController.text.trim();
    final muscle = _primaryMuscle;
    if (name.isEmpty || muscle == null) {
      setState(
        () => _error =
            'Geef eerst een naam en een spiergroep; daar wordt de '
            'tekening uit gemaakt.',
      );
      return;
    }

    final asked = await promptForText(
      context,
      title: slot == _Slot.start
          ? 'Wat toont de beginhouding?'
          : 'Wat toont de eindhouding?',
      initialValue: ImageGenerator.describe(
        name: name,
        equipment: _how?.equipment?.trim(),
        start: slot == _Slot.start,
      ),
      hintText: 'In het Engels - daar tekent het model het best van.',
      confirmLabel: 'Tekenen',
      maxLines: 4,
      maxLength: ImageGenerator.maxPromptLength,
      capitalization: TextCapitalization.none,
    );
    final wanted = asked?.trim();
    if (wanted == null || wanted.isEmpty || !mounted) return;

    final again = _drawn.contains(slot);
    setState(() {
      _busy = true;
      _error = null;
      if (_seed == null || again) _seed = Random().nextInt(1 << 31);
    });
    try {
      final fileName = await ref
          .read(exerciseEditorProvider)
          .drawFrame(
            name: name,
            start: slot == _Slot.start,
            equipment: _how?.equipment?.trim(),
            prompt: wanted,
            seed: _seed,
          );
      if (!mounted) return;
      if (fileName == null) {
        setState(() => _error = 'Er staat geen Hugging Face-token ingesteld.');
        return;
      }
      setState(() {
        _setFrame(slot, fileName);
        _drawn.add(slot);
      });
    } on CoachException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// [canDraw] comes from build, where it is watched.
  ///
  /// Reading it here instead answers "still loading" when nothing is
  /// subscribed to the settings - which would read as "no token" and hide the
  /// option from someone who has one.
  Future<void> _pickFrame(_Slot slot, {required bool canDraw}) async {
    final source = await showAppSheet<Object>(
      context: context,
      title: 'Waar komt de foto vandaan?',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Nu een foto maken'),
            onTap: () => Navigator.of(context).pop(ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Uit de galerij kiezen'),
            onTap: () => Navigator.of(context).pop(ImageSource.gallery),
          ),
          if (canDraw)
            ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: const Text('Laten tekenen'),
              subtitle: const Text(
                'Een tekening van het materiaal, geen foto van de uitvoering. '
                'Kost tegoed bij Hugging Face.',
              ),
              onTap: () => Navigator.of(context).pop(_draw),
            ),
        ],
      ),
    );
    if (source == null) return;
    if (source == _draw) {
      await _drawFrame(slot);
      return;
    }
    if (source is! ImageSource) return;
    // The camera is FitLog's own (DECISIONS 341).
    String? taken;
    if (source == ImageSource.camera) {
      if (!mounted) return;
      taken = await takeFitPhoto(
        context,
        title: slot == _Slot.start ? 'Beginhouding' : 'Eindhouding',
        gallery: false,
      );
      if (taken == null || !mounted) return;
    }

    setState(() => _busy = true);
    try {
      final fileName = await ref
          .read(exerciseEditorProvider)
          .pickFrame(
            source: source,
            exerciseId: widget.exerciseId,
            isStart: slot == _Slot.start,
            taken: taken,
          );
      if (fileName == null || !mounted) return;
      setState(() => _setFrame(slot, fileName));
    } on UnreadableImageException {
      if (mounted) {
        showMessage(
          context,
          MessageKind.failed,
          'Dat bestand kon niet als foto gelezen worden',
        );
      }
    } on Object catch (error) {
      if (mounted) {
        showMessage(
          context,
          MessageKind.failed,
          'Foto opslaan lukte niet',
          detail: '$error',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _setFrame(_Slot slot, String? fileName) {
    // Whatever lands here now, it is not the drawing that was in this slot.
    // The caller that draws puts the mark back.
    _drawn.remove(slot);
    final previous = slot == _Slot.start ? _startImage : _endImage;
    if (previous != null) _replaced.add(previous);
    if (slot == _Slot.start) {
      _startImage = fileName;
    } else {
      _endImage = fileName;
    }
  }

  Future<void> _pickMain(List<String> muscles) async {
    FocusScope.of(context).unfocus();
    final picked = await pickMuscle(
      context,
      current: _primaryMuscle,
      muscles: muscles,
      onAddNew: (context) => addOwnMuscle(context, ref),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _primaryMuscle = picked;
      _secondaryMuscles.remove(picked);
      _muscleError = null;
    });
  }

  Future<void> _pickAlong(List<String> muscles) async {
    FocusScope.of(context).unfocus();
    final picked = await pickMusclesAlong(
      context,
      main: _primaryMuscle,
      current: _secondaryMuscles,
      muscles: muscles,
      onAddNew: (context) => addOwnMuscle(context, ref),
    );
    if (picked == null || !mounted) return;
    setState(
      () => _secondaryMuscles
        ..clear()
        ..addAll(picked),
    );
  }

  Future<void> _pickHow() async {
    FocusScope.of(context).unfocus();
    final picked = await pickHow(context, current: _how);
    if (picked == null || !mounted) return;
    setState(() {
      _how = picked;
      _howError = null;
    });
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final primary = _primaryMuscle;
    final how = _how;
    if (name.isEmpty || primary == null || how == null) {
      setState(() {
        _nameError = name.isEmpty ? 'Geef de oefening een naam.' : null;
        _muscleError = primary == null ? 'Kies een hoofdspier.' : null;
        _howError = how == null ? 'Kies waarmee je ze doet.' : null;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
      if (name.isEmpty) _nameFocus.requestFocus();
      return;
    }

    final editor = ref.read(exerciseEditorProvider);
    final equipment = how.equipment?.trim() ?? '';

    String id;
    if (widget.exerciseId == null) {
      id = await editor.create(
        name: name,
        primaryMuscle: primary,
        secondaryMuscles: _secondaryMuscles.toList(),
        category: how.category,
        equipment: equipment.isEmpty ? null : equipment,
        instructions: _notesController.text,
        startImageFile: _startImage,
        endImageFile: _endImage,
        imagesGenerated: _drawn.isNotEmpty,
      );
    } else {
      id = widget.exerciseId!;
      await editor.update(
        id: id,
        name: name,
        primaryMuscle: primary,
        secondaryMuscles: _secondaryMuscles.toList(),
        category: how.category,
        equipment: equipment.isEmpty ? null : equipment,
        instructions: _notesController.text,
        startImageFile: _startImage,
        endImageFile: _endImage,
        imagesGenerated: _drawn.isNotEmpty,
      );
    }

    // Only now, with the row pointing somewhere else, are the files it used to
    // point at safe to remove.
    for (final fileName in _replaced) {
      if (fileName == _startImage || fileName == _endImage) continue;
      await editor.discardFrame(fileName);
    }

    if (mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final muscles = ref.watch(muscleOptionsProvider).value ?? const [];
    final paths = ref.watch(appPathsProvider).value;
    // Watched, not read: see _pickFrame.
    final canDraw = ref.watch(canDrawImagesProvider);

    if (widget.exerciseId != null) {
      final existing = ref
          .watch(exerciseByIdProvider(widget.exerciseId!))
          .value;
      if (existing != null) _prefill(existing);
    }

    return Scaffold(
      appBar: AppBar(
        title: BarTitle(
          widget.exerciseId == null ? 'Eigen oefening' : 'Bewerken',
        ),
        titleSpacing: 0,
        actions: [
          ListenableBuilder(
            listenable: _nameController,
            builder: (context, _) => SaveButton(
              ready:
                  _nameController.text.trim().isNotEmpty &&
                  _primaryMuscle != null &&
                  _how != null,
              onPressed: _save,
            ),
          ),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.lg,
        ),
        children: [
          TextField(
            controller: _nameController,
            focusNode: _nameFocus,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Naam',
              error: _nameError == null ? null : FieldError(_nameError!),
            ),
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SectionHeader('Spieren', padding: _heading),
          TourSpot(
            id: 'eigen-spieren',
            child: AppCard(
              padding: EdgeInsets.zero,
              child: RowList(
                inset: 0,
                children: [
                  _PickRow(
                    label: 'Hoofdspier',
                    text: _primaryMuscle == null
                        ? null
                        : Formatters.muscle(_primaryMuscle!),
                    hint: 'Kies een spier',
                    muscle: _primaryMuscle,
                    onTap: () => _pickMain(muscles),
                  ),
                  _PickRow(
                    label: 'Werken mee',
                    text: _secondaryMuscles.isEmpty
                        ? null
                        : Formatters.capitalised(_listed(_secondaryMuscles)),
                    hint: 'Mag leeg blijven',
                    muscle: _secondaryMuscles.firstOrNull,
                    onTap: () => _pickAlong(muscles),
                  ),
                ],
              ),
            ),
          ),
          _Missing(_muscleError),
          const SectionHeader('Hoe doe je ze?', padding: _heading),
          AppCard(
            padding: EdgeInsets.zero,
            child: _PickRow(
              label: _how == null
                  ? 'Materiaal of soort'
                  : exerciseCategoryDescription(_how!.category.base),
              text: _how?.label,
              hint: 'Kies waarmee',
              kit: _how == null ? null : howPicture(_how!),
              onTap: _pickHow,
            ),
          ),
          _Missing(_howError),
          const SectionHeader(
            'Uitvoering',
            note: 'mag leeg',
            padding: _heading,
          ),
          TextField(
            controller: _notesController,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Uitleg',
              hintText: 'Hoe voer je ze uit?',
              alignLabelWithHint: true,
              floatingLabelBehavior: FloatingLabelBehavior.always,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (slot, label, fileName) in [
                (_Slot.start, 'Beginhouding', _startImage),
                (_Slot.end, 'Eindhouding', _endImage),
              ]) ...[
                if (slot == _Slot.end) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _FrameSlot(
                    label: label,
                    fileName: fileName,
                    // Two of the same height, whichever has a photo.
                    tall: _startImage != null || _endImage != null,
                    paths: paths,
                    enabled: !_busy,
                    onPick: () => _pickFrame(slot, canDraw: canDraw),
                    onClear: () => setState(() => _setFrame(slot, null)),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Loose(
            child: Text(
              'Met twee foto\'s speelt de beweging zich af.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Reveal(
            child: _error != null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.lg),
                      InfoBanner(
                        message: _error!,
                        icon: Icons.error_outline,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ],
                  )
                : null,
          ),
          if (widget.exerciseId != null) ...[
            const SizedBox(height: AppSpacing.xxl),
            OutlinedButton.icon(
              onPressed: () async {
                final ok = await confirm(
                  context,
                  title: 'Oefening verwijderen?',
                  message:
                      'Als de oefening al in een workout voorkomt, wordt ze '
                      'verborgen in plaats van verwijderd, zodat je '
                      'geschiedenis intact blijft.',
                  confirmLabel: 'Verwijderen',
                  destructive: true,
                );
                if (!ok || !context.mounted) return;
                final deleted = await ref
                    .read(exerciseEditorProvider)
                    .removeOrArchive(widget.exerciseId!);
                if (!context.mounted) return;
                showMessage(
                  context,
                  MessageKind.removed,
                  deleted ? 'Oefening verwijderd' : 'Oefening verborgen',
                );
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Oefening verwijderen'),
            ),
          ],
        ],
      ),
    );
  }
}

enum _Slot { start, end }

const _heading = EdgeInsets.fromLTRB(
  AppSpacing.md,
  AppSpacing.xl,
  AppSpacing.md,
  AppSpacing.sm,
);

/// `borst`, `triceps en trapezius`, `borst, triceps en nek`.
String _listed(Iterable<String> names) {
  final all = names.toList();
  if (all.length < 2) return all.join();
  return '${all.take(all.length - 1).join(', ')} en ${all.last}';
}

/// What is missing in the card above it.
class _Missing extends StatelessWidget {
  const _Missing(this.text);

  final String? text;

  @override
  Widget build(BuildContext context) => Reveal(
    child: text == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.lg,
              top: AppSpacing.sm,
            ),
            child: FieldError(text!),
          ),
  );
}

/// One thing to choose, with a picture of what it is now.
class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.label,
    required this.text,
    required this.hint,
    required this.onTap,
    this.muscle,
    this.kit,
  });

  final String label;

  /// What is chosen, or null: then [hint] stands there.
  final String? text;
  final String hint;
  final String? muscle;
  final String? kit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final ground = theme.colorScheme.surfaceContainerHighest;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 68,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ground,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              child: MuscleFigure.knows(muscle)
                  ? MuscleFigure.muscle(
                      muscle!,
                      size: const Size(66, 48),
                      ground: ground,
                    )
                  : kit != null
                  ? SizedBox(
                      width: 60,
                      child: FittedBox(child: KitFigure(kit!, ground: ground)),
                    )
                  : Icon(
                      text == null ? Icons.add : Icons.more_horiz_rounded,
                      color: muted,
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                  Text(
                    text ?? hint,
                    style: text == null
                        ? theme.textTheme.bodyLarge?.copyWith(color: muted)
                        : theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            const RowArrow(),
          ],
        ),
      ),
    );
  }
}

/// One of the two picture slots: a preview once filled, a prompt while empty.
class _FrameSlot extends StatelessWidget {
  const _FrameSlot({
    required this.label,
    required this.fileName,
    required this.tall,
    required this.paths,
    required this.enabled,
    required this.onPick,
    required this.onClear,
  });

  final String label;
  final String? fileName;
  final bool tall;
  final AppPaths? paths;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final name = fileName;
    final file = name == null ? null : paths?.photoFile(name);
    final height = MediaQuery.textScalerOf(context).scale(14) * 1.4 + 112;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: tall ? height * 1.7 : height,
          child: AppCard(
            padding: EdgeInsets.zero,
            onTap: enabled ? onPick : null,
            child: file == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(Icons.photo_camera_outlined, color: muted),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  )
                : Semantics(
                    label: label,
                    button: true,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                      child: photoImage(
                        file,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (context, error, stack) => Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: muted,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        if (file != null)
          TextButton.icon(
            onPressed: enabled ? onClear : null,
            icon: const Icon(Icons.close, size: 16),
            label: const Text('Verwijderen'),
          ),
      ],
    );
  }
}
