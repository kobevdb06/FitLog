import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/dialogs.dart';
import '../domain/nutrition_format.dart';
import '../domain/photo_estimate.dart' show PhotoEstimateException;
import 'entry_sheet.dart' show NumberField;
import 'photo_estimate_screen.dart';

/// A food of your own, new or changed: its values per 100 g, and a
/// portion. Pops with the saved [FoodRow].
class FoodEditScreen extends ConsumerStatefulWidget {
  const FoodEditScreen({
    super.key,
    this.foodId,
    this.barcode,
    this.name,
    this.draft,
  });

  /// Null for a new food.
  final String? foodId;

  /// For a new food: the barcode a scan found nowhere, already normalized.
  final String? barcode;

  /// For a new food: what you searched for.
  final String? name;

  /// For a new food: what Open Food Facts knew of it, to fill in the rest.
  final FoodDraft? draft;

  @override
  ConsumerState<FoodEditScreen> createState() => _FoodEditScreenState();
}

class _FoodEditScreenState extends ConsumerState<FoodEditScreen> {
  final _name = TextEditingController();
  final _brand = TextEditingController();
  final _barcode = TextEditingController();
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  final _fiber = TextEditingController();
  final _servingName = TextEditingController();
  final _servingGrams = TextEditingController();

  FoodRow? _food;

  /// A photo of the label on its way to Gemini.
  bool _reading = false;

  /// Filled in from a label: the screen says to check it.
  bool _fromLabel = false;

  /// Stays `off` for a product of Open Food Facts, also after a change.
  String get _source => _food?.source ?? widget.draft?.source ?? FoodSource.own;
  bool _loaded = false;
  bool _saving = false;
  String? _error;

  List<TextEditingController> get _all => [
    _name,
    _brand,
    _barcode,
    _kcal,
    _protein,
    _carbs,
    _fat,
    _fiber,
    _servingName,
    _servingGrams,
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.foodId;
    if (widget.draft case final draft? when id == null) {
      _name.text = draft.name;
      _brand.text = draft.brand ?? '';
      _barcode.text = draft.barcode ?? '';
      _kcal.text = draft.kcal100g > 0 ? fieldNumber(draft.kcal100g) : '';
      _protein.text = fieldNumber(draft.protein100g);
      _carbs.text = fieldNumber(draft.carbs100g);
      _fat.text = fieldNumber(draft.fat100g);
      _fiber.text = fieldNumber(draft.fiber100g);
    } else if (id == null) {
      _barcode.text = widget.barcode ?? '';
      _name.text = widget.name ?? '';
    } else {
      final food = await ref.read(databaseProvider).nutritionDao.foodById(id);
      if (food != null) {
        _food = food;
        _name.text = food.name;
        _brand.text = food.brand ?? '';
        _barcode.text = food.barcode ?? '';
        _kcal.text = fieldNumber(food.kcal100g);
        _protein.text = fieldNumber(food.protein100g);
        _carbs.text = fieldNumber(food.carbs100g);
        _fat.text = fieldNumber(food.fat100g);
        _fiber.text = fieldNumber(food.fiber100g);
        _servingName.text = food.servingName ?? '';
        _servingGrams.text = fieldNumber(food.servingGrams);
      }
    }
    if (mounted) setState(() => _loaded = true);
  }

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  /// The draft, or a sentence saying what is wrong.
  (FoodDraft?, String?) _draft() {
    final name = _name.text.trim();
    if (name.isEmpty) return (null, 'Geef het een naam.');
    final kcal = parseNutritionNumber(_kcal.text);
    if (kcal == null) return (null, 'Vul de kcal per 100 g in.');
    double? optional(TextEditingController c, String what) {
      if (c.text.trim().isEmpty) return null;
      final value = parseNutritionNumber(c.text);
      if (value == null) throw FormatException('$what is geen getal.');
      return value;
    }

    try {
      final barcodeText = _barcode.text.trim();
      final barcode = barcodeText.isEmpty
          ? null
          : normalizeBarcode(barcodeText);
      if (barcodeText.isNotEmpty && barcode == null) {
        return (null, 'Die barcode klopt niet.');
      }
      final servingGrams = optional(_servingGrams, 'De portie');
      final servingName = _servingName.text.trim();
      return (
        FoodDraft(
          name: name,
          brand: _brand.text.trim().isEmpty ? null : _brand.text.trim(),
          barcode: barcode,
          kcal100g: kcal,
          protein100g: optional(_protein, 'Eiwit'),
          carbs100g: optional(_carbs, 'Koolhydraten'),
          fat100g: optional(_fat, 'Vet'),
          fiber100g: optional(_fiber, 'Vezels'),
          servingGrams: servingGrams == null || servingGrams <= 0
              ? null
              : servingGrams,
          servingName: servingGrams == null || servingName.isEmpty
              ? null
              : servingName,
          source: _source,
        ),
        null,
      );
    } on FormatException catch (e) {
      return (null, e.message);
    }
  }

  Future<void> _save() async {
    final (draft, error) = _draft();
    if (draft == null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final dao = ref.read(databaseProvider).nutritionDao;
    final barcode = draft.barcode;
    if (barcode != null) {
      final other = await dao.foodByBarcode(barcode);
      if (other != null && other.id != _food?.id) {
        setState(() {
          _saving = false;
          _error = 'Die barcode hoort al bij "${other.name}".';
        });
        return;
      }
    }
    final id = await dao.saveFood(draft, id: _food?.id);
    final saved = await dao.foodById(id);
    if (mounted) context.pop(saved);
  }

  /// A photo of the nutrition table, read by Gemini, into the fields: for a
  /// product Open Food Facts does not know (DECISIONS 329). Nothing is
  /// saved; you check and tap Opslaan.
  Future<void> _readLabel() async {
    if (_reading) return;
    final db = ref.read(databaseProvider);
    if (!(await db.settingsDao.getSettings()).nutritionPhotoOk) {
      if (!mounted || !await confirmPhoto(context, ref)) return;
      await db.settingsDao.updateSettings(
        const AppSettingsTableCompanion(nutritionPhotoOk: Value(true)),
      );
    }
    if (!mounted) return;
    final photo = await pickPlate(context, longEdge: kLabelLongEdge);
    if (photo == null || !mounted) return;
    setState(() {
      _reading = true;
      _error = null;
    });
    try {
      final label = await ref
          .read(photoEstimatorProvider)
          .readLabel(
            photo,
            stillWanted: () =>
                mounted && (ModalRoute.of(context)?.isCurrent ?? false),
          );
      if (!mounted) return;
      setState(() {
        if (_name.text.trim().isEmpty && label.name != null) {
          _name.text = label.name!;
        }
        if (_brand.text.trim().isEmpty && label.brand != null) {
          _brand.text = label.brand!;
        }
        _kcal.text = fieldNumber(label.kcal100g);
        _protein.text = fieldNumber(label.protein100g);
        _carbs.text = fieldNumber(label.carbs100g);
        _fat.text = fieldNumber(label.fat100g);
        _fiber.text = fieldNumber(label.fiber100g);
        if (label.servingGrams case final g?) {
          _servingGrams.text = fieldNumber(g);
          if (_servingName.text.trim().isEmpty) _servingName.text = '1 portie';
        }
        _fromLabel = true;
      });
    } on PhotoEstimateException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _archive() async {
    final food = _food;
    if (food == null) return;
    final ok = await confirm(
      context,
      title: 'Uit je lijsten halen?',
      message:
          'Wat je ervan at, blijft staan. Scan je de barcode opnieuw, dan '
          'komt het terug.',
      confirmLabel: 'Uit de lijsten',
    );
    if (!ok || !mounted) return;
    await ref
        .read(databaseProvider)
        .nutritionDao
        .setArchived(food.id, archived: true);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final food = _food;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.foodId == null ? 'Nieuw product' : 'Product'),
        actions: [
          if (food != null)
            IconButton(
              icon: Icon(food.favorite ? Icons.star : Icons.star_border),
              tooltip: food.favorite ? 'Geen favoriet meer' : 'Favoriet',
              onPressed: () async {
                final dao = ref.read(databaseProvider).nutritionDao;
                await dao.setFavorite(food.id, favorite: !food.favorite);
                final again = await dao.foodById(food.id);
                if (mounted) setState(() => _food = again);
              },
            ),
          if (food != null)
            IconButton(
              icon: const Icon(Icons.archive_outlined),
              tooltip: 'Uit je lijsten',
              onPressed: _archive,
            ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              children: [
                if (ref.watch(photoEstimateAvailableProvider))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: OutlinedButton.icon(
                      onPressed: _reading ? null : _readLabel,
                      icon: _reading
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.document_scanner_outlined),
                      label: const Text('Foto van het etiket'),
                    ),
                  ),
                if (_fromLabel)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      'Gelezen door Gemini van je foto: kijk de waarden na '
                      'voor je bewaart.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (_source == FoodSource.openFoodFacts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      'Gegevens van Open Food Facts, onder de Open Database '
                      'License. Door vrijwilligers ingevoerd: kijk ze na.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: TextField(
                    controller: _name,
                    autofocus: widget.foodId == null && _name.text.isEmpty,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Naam'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: TextField(
                    controller: _brand,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Merk (mag leeg)',
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: TextField(
                    controller: _barcode,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Barcode (mag leeg)',
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Per 100 g', style: theme.textTheme.titleSmall),
                NumberField(
                  controller: _kcal,
                  label: 'Energie',
                  suffix: 'kcal',
                ),
                NumberField(
                  controller: _protein,
                  label: 'Eiwit (mag leeg)',
                  suffix: 'g',
                ),
                NumberField(
                  controller: _carbs,
                  label: 'Koolhydraten (mag leeg)',
                  suffix: 'g',
                ),
                NumberField(
                  controller: _fat,
                  label: 'Vet (mag leeg)',
                  suffix: 'g',
                ),
                NumberField(
                  controller: _fiber,
                  label: 'Vezels (mag leeg)',
                  suffix: 'g',
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Een portie (mag leeg)',
                  style: theme.textTheme.titleSmall,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: TextField(
                    controller: _servingName,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Naam, bv. 1 boterham',
                    ),
                  ),
                ),
                NumberField(
                  controller: _servingGrams,
                  label: 'Gewicht',
                  suffix: 'g',
                ),
                if (_error case final error?) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(error, style: TextStyle(color: theme.colorScheme.error)),
                ],
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('Opslaan'),
                ),
              ],
            ),
    );
  }
}
