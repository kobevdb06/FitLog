import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/photos/photo_store.dart';
import '../../../core/photos/picked_copy.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/dialogs.dart';
import '../../chat/data/ai_client.dart' show CoachProvider;
import '../../chat/presentation/chat_providers.dart';
import '../data/photo_estimator.dart';
import '../domain/nutrition_format.dart';
import '../domain/photo_estimate.dart';
import 'entry_sheet.dart';

part 'photo_estimate_screen.g.dart';

/// The long edge a plate is sent at: the coach's own (DECISIONS 324).
const int kPlateLongEdge = 768;

@riverpod
PhotoEstimator photoEstimator(Ref ref) => PhotoEstimator(
  db: ref.watch(databaseProvider),
  newClient: ref.watch(coachClientFactoryProvider),
  model: ref.watch(coachModelProvider),
);

/// Whether the photo button is there: nutrition on and a key for the coach.
@riverpod
bool photoEstimateAvailable(Ref ref) =>
    ref.watch(coachEnabledProvider) &&
    ref.watch(coachProviderProvider) == CoachProvider.gemini;

/// Takes a photo or picks one, and gives it back scaled down, upright and
/// without the camera's metadata. The picker's own copy is gone by then,
/// whatever happened. Null when you backed out or it could not be read.
Future<Uint8List?> pickPlate(BuildContext context) async {
  final source = await showAppSheet<ImageSource>(
    context: context,
    title: 'Foto van je eten',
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
          title: const Text('Uit je galerij'),
          onTap: () => Navigator.of(context).pop(ImageSource.gallery),
        ),
      ],
    ),
  );
  if (source == null) return null;
  final picked = await ImagePicker().pickImage(source: source, maxWidth: 2400);
  if (picked == null) return null;
  try {
    final bytes = await File(picked.path).readAsBytes();
    return await compute(
      (Uint8List b) => PhotoStore.processBytes(b, maxLongEdge: kPlateLongEdge),
      bytes,
    );
  } on Object {
    return null;
  } finally {
    await forgetPickedCopy(picked.path);
  }
}

/// A photo of a plate: what goes where before anything does, the estimate
/// to check and change, and only then into your day (DECISIONS 324).
class PhotoEstimateScreen extends ConsumerStatefulWidget {
  const PhotoEstimateScreen({
    super.key,
    required this.photo,
    required this.day,
    required this.meal,
  });

  /// Scaled down and without metadata; kept in memory only.
  final Uint8List photo;
  final int day;
  final Meal meal;

  @override
  ConsumerState<PhotoEstimateScreen> createState() =>
      _PhotoEstimateScreenState();
}

class _PhotoEstimateScreenState extends ConsumerState<PhotoEstimateScreen> {
  late Meal _meal = widget.meal;
  bool _busy = false;
  bool _saving = false;
  String? _error;
  PhotoEstimate? _estimate;
  List<PhotoItem> _items = const [];

  Future<bool> _agreed() async {
    final db = ref.read(databaseProvider);
    if ((await db.settingsDao.getSettings()).nutritionPhotoOk) return true;
    if (!mounted) return false;
    final ok = await confirmPhoto(context);
    if (!ok) return false;
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(nutritionPhotoOk: Value(true)),
    );
    return true;
  }

  Future<void> _estimateIt() async {
    if (_busy) return;
    // The agreement first, then the spinner: not one turning behind it.
    if (!await _agreed() || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final estimate = await ref
          .read(photoEstimatorProvider)
          .estimate(widget.photo);
      if (!mounted) return;
      setState(() {
        _estimate = estimate;
        _items = estimate.items;
        if (estimate.items.isEmpty) {
          _error = 'Gemini zag geen eten op deze foto.';
        }
      });
    } on PhotoEstimateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeGrams(int index) async {
    final item = _items[index];
    final text = await promptForText(
      context,
      title: '${item.name} (g)',
      initialValue: fieldNumber(item.grams),
    );
    if (text == null) return;
    final grams = parseNutritionNumber(text, above0: true);
    if (grams == null) return;
    setState(() {
      _items = [..._items]..[index] = item.withGrams(grams);
    });
  }

  Future<void> _addItem() async {
    final result = await showQuickSheet(context, meal: _meal);
    if (result == null) return;
    setState(() {
      _items = [
        ..._items,
        PhotoItem(
          name: result.draft.name,
          grams: 0,
          macros: result.draft.macros,
        ),
      ];
    });
  }

  Future<void> _save() async {
    if (_saving || _items.isEmpty) return;
    setState(() => _saving = true);
    await ref
        .read(databaseProvider)
        .nutritionDao
        .logEntries(
          [
            for (final item in _items)
              EntryDraft(
                name: item.name,
                grams: item.grams > 0 ? item.grams : null,
                macros: item.macros,
              ),
          ],
          day: widget.day,
          meal: _meal,
          source: EntrySource.photo,
        );
    if (!mounted) return;
    showSnack(context, 'Toegevoegd bij ${_meal.label.toLowerCase()}');
    context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estimate = _estimate;
    final total = NutritionTotals.of(_items.map((i) => i.macros));
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Schatting van je foto')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Image.memory(
              widget.photo,
              height: 200,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (context, _, _) => const SizedBox(
                height: 200,
                child: Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (estimate == null) ...[
            Text(
              'Deze foto gaat naar Google Gemini, met jouw sleutel, en telt '
              'als een vraag aan de coach. Met een gratis sleutel mag Google '
              'ze gebruiken om zijn diensten te verbeteren. FitLog bewaart '
              'de foto niet.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: _busy ? null : _estimateIt,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_outlined),
              label: const Text('Schat met Gemini'),
            ),
          ] else ...[
            Text(
              'Schatting door AI, kan er flink naast zitten · '
              '${estimate.confidenceLabel}',
              style: theme.textTheme.titleSmall,
            ),
            if (estimate.note case final note?)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(note, style: muted),
              ),
            const SizedBox(height: AppSpacing.sm),
            for (final (i, item) in _items.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.name),
                subtitle: Text(
                  [
                    if (item.grams > 0) '${gramsNumber(item.grams)} g',
                    kcalLabel(item.macros.kcal),
                    'eiwit ${entryMacro(item.macros.protein)}',
                  ].join(' · '),
                ),
                onTap: item.grams > 0 ? () => _changeGrams(i) : null,
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: '${item.name} schrappen',
                  onPressed: () =>
                      setState(() => _items = [..._items]..removeAt(i)),
                ),
              ),
            TextButton.icon(
              onPressed: _addItem,
              icon: const Icon(Icons.add),
              label: const Text('Onderdeel toevoegen'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Samen ${kcalLabel(total.kcal)} · eiwit ${macroLabel(total.protein)}',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            MealChips(meal: _meal, onChanged: (m) => setState(() => _meal = m)),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _items.isEmpty || _saving ? null : _save,
              child: Text('Toevoegen aan ${_meal.label}'),
            ),
          ],
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Text(
                error,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}

/// The agreement for a photo, the first time (DECISIONS 324).
Future<bool> confirmPhoto(BuildContext context) => confirm(
  context,
  title: 'Foto naar Google?',
  message:
      'Voor een schatting gaat je foto naar Google Gemini, met je eigen '
      'sleutel; verder niets, geen gesprek en niets uit je logboek. Met een '
      'gratis sleutel mag Google ze gebruiken om zijn diensten te '
      'verbeteren. FitLog bewaart de foto niet.\n\n'
      'Je kan dit intrekken onder Instellingen → Voeding.',
  confirmLabel: 'Akkoord',
);
