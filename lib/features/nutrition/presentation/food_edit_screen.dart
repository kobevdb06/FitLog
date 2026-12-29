import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/rows.dart';
import '../../share/domain/product_code.dart';
import '../../share/presentation/qr_view.dart';
import '../domain/nutrition_format.dart';
import '../domain/photo_estimate.dart' show PhotoEstimateException;
import 'barcode_scan_screen.dart';
import 'photo_estimate_screen.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/theme/app_motion.dart';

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

  /// For a new food: the fields from Open Food Facts or a shared product.
  final FoodDraft? draft;

  @override
  ConsumerState<FoodEditScreen> createState() => _FoodEditScreenState();
}

const _heading = EdgeInsets.fromLTRB(
  AppSpacing.md,
  AppSpacing.xl,
  AppSpacing.md,
  AppSpacing.sm,
);

class _FoodEditScreenState extends ConsumerState<FoodEditScreen> {
  final _scroll = ScrollController();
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
      final fromQr = draft.source == FoodSource.own;
      final format = fromQr ? _qrNumber : fieldNumber;
      _kcal.text = fromQr || draft.kcal100g > 0 ? format(draft.kcal100g) : '';
      _protein.text = format(draft.protein100g);
      _carbs.text = format(draft.carbs100g);
      _fat.text = format(draft.fat100g);
      _fiber.text = format(draft.fiber100g);
      _servingGrams.text = format(draft.servingGrams);
      _servingName.text = draft.servingName ?? '';
    } else if (id == null) {
      _barcode.text = widget.barcode ?? '';
      _name.text = widget.name ?? '';
    } else {
      final food = await ref.read(databaseProvider).nutritionDao.foodById(id);
      if (!mounted) return;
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

  /// Keep the QR code's precision when the fields are saved as received.
  String _qrNumber(double? value) {
    if (value == null) return '';
    return value
        .toString()
        .replaceFirst(RegExp(r'\.0$'), '')
        .replaceAll('.', ',');
  }

  @override
  void dispose() {
    _scroll.dispose();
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
      final protein = optional(_protein, 'Eiwit');
      final carbs = optional(_carbs, 'Koolhydraten');
      final fat = optional(_fat, 'Vet');
      // In 100 g there are no more than 100 g of them together (337).
      // A hair of room, so a double adding up to exactly 100 passes.
      if ((protein ?? 0) + (carbs ?? 0) + (fat ?? 0) > 100 + 1e-6) {
        return (
          null,
          'Eiwit, koolhydraten en vet samen zijn meer dan 100 g per 100 g.',
        );
      }
      return (
        FoodDraft(
          name: name,
          brand: _brand.text.trim().isEmpty ? null : _brand.text.trim(),
          barcode: barcode,
          kcal100g: kcal,
          protein100g: protein,
          carbs100g: carbs,
          fat100g: fat,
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

  /// What is wrong stands at the top, under the button you tapped.
  void _say(String? error) {
    setState(() => _error = error);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _save() async {
    if (_saving) return;
    final (draft, error) = _draft();
    if (draft == null) {
      _say(error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final db = ref.read(databaseProvider);
    final dao = db.nutritionDao;
    final (saved, conflict) = await db.transaction(() async {
      if (draft.barcode case final barcode?) {
        final other = await dao.foodByBarcode(barcode);
        if (other != null && other.id != _food?.id) return (null, other.name);
      }
      final id = await dao.saveFood(draft, id: _food?.id);
      return (await dao.foodById(id), null);
    });
    if (!mounted) return;
    if (conflict != null) {
      _saving = false;
      _say('Die barcode hoort al bij "$conflict".');
      return;
    }
    context.pop(saved);
  }

  void _share(FoodRow food) {
    if (_saving) return;
    final String code;
    try {
      code = encodeProductQr(
        SharedProduct(
          name: food.name,
          brand: food.brand,
          barcode: food.barcode,
          kcal100g: food.kcal100g,
          protein100g: food.protein100g,
          carbs100g: food.carbs100g,
          fat100g: food.fat100g,
          fiber100g: food.fiber100g,
          servingName: food.servingName,
          servingGrams: food.servingGrams,
        ),
      );
    } on FormatException catch (error) {
      showMessage(context, MessageKind.failed, error.message);
      return;
    }
    showDialog<void>(
      animationStyle: AppMotion.popup,
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        title: const Text('Product delen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: QrView(
                  data: code,
                  size: 240,
                  semanticLabel: 'QR-code met het product',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Text('Scan deze code bij Log voeding → Barcode.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Sluiten'),
          ),
        ],
      ),
    );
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
    final photo = await pickPlate(
      context,
      longEdge: kLabelLongEdge,
      title: 'Foto van het etiket',
      hint: 'Zet de voedingswaarden in het kader',
    );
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

  Future<void> _toggleFavorite(FoodRow food) async {
    final dao = ref.read(databaseProvider).nutritionDao;
    await dao.setFavorite(food.id, favorite: !food.favorite);
    final again = await dao.foodById(food.id);
    if (mounted) setState(() => _food = again);
  }

  Future<void> _scanBarcode() async {
    FocusScope.of(context).unfocus();
    final code = await BarcodeScanScreen.open(context);
    if (code != null && mounted) setState(() => _barcode.text = code);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final food = _food;
    return Scaffold(
      appBar: AppBar(
        title: BarTitle(widget.foodId == null ? 'Nieuw product' : 'Product'),
        titleSpacing: 0,
        actions: [
          if (food != null)
            PopupMenuButton<VoidCallback>(
              popUpAnimationStyle: AppMotion.popup,
              tooltip: 'Meer',
              onSelected: (action) => action(),
              itemBuilder: (context) => [
                if (food.source == FoodSource.own)
                  menuItem(
                    value: () => _share(food),
                    icon: Icons.qr_code,
                    label: 'Delen',
                  ),
                menuItem(
                  value: () => _toggleFavorite(food),
                  icon: food.favorite ? Icons.star : Icons.star_border,
                  label: food.favorite ? 'Geen favoriet meer' : 'Favoriet',
                ),
                menuItem(
                  value: _archive,
                  icon: Icons.archive_outlined,
                  label: 'Uit je lijsten',
                ),
              ],
            ),
          ListenableBuilder(
            listenable: Listenable.merge([_name, _kcal]),
            builder: (context, _) => SaveButton(
              ready:
                  _name.text.trim().isNotEmpty && _kcal.text.trim().isNotEmpty,
              onPressed: _saving || !_loaded ? null : _save,
            ),
          ),
        ],
      ),
      body: Arriving(
        child: !_loaded
            ? const PageLoading()
            : ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                children: [
                  Reveal(
                    child: switch (_error) {
                      final error? => Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Loose(child: FieldError(error)),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ),
                      _ => null,
                    },
                  ),
                  if (widget.draft?.source == FoodSource.own)
                    const Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Loose(
                        child: Text(
                          'Gescand via QR. Kijk de waarden na voor je bewaart.',
                        ),
                      ),
                    ),
                  if (ref.watch(photoEstimateAvailableProvider))
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: OutlinedButton.icon(
                        onPressed: _reading ? null : _readLabel,
                        icon: _reading
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.document_scanner_outlined),
                        label: const Text('Foto van het etiket'),
                      ),
                    ),
                  Reveal(
                    child: _fromLabel
                        ? Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: Loose(
                              child: Text(
                                'Gelezen door Gemini van je foto: kijk de waarden na '
                                'voor je bewaart.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          )
                        : null,
                  ),
                  if (_source == FoodSource.openFoodFacts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Loose(
                        child: Text(
                          'Gegevens van Open Food Facts, onder de Open Database '
                          'License. Door vrijwilligers ingevoerd: kijk ze na.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  TextField(
                    controller: _name,
                    autofocus: widget.foodId == null && _name.text.isEmpty,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Naam'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: _brand,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Merk, mag leeg',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: _barcode,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Barcode, mag leeg',
                      suffixIcon: IconButton(
                        tooltip: 'Barcode scannen',
                        onPressed: _scanBarcode,
                        icon: const Icon(Icons.qr_code_scanner),
                      ),
                    ),
                  ),
                  const SectionHeader('Per 100 g', padding: _heading),
                  NumberCard(
                    children: [
                      NumberRow(
                        controller: _kcal,
                        label: 'Energie',
                        suffix: 'kcal',
                      ),
                      for (final (label, controller) in [
                        ('Eiwit', _protein),
                        ('Koolhydraten', _carbs),
                        ('Vet', _fat),
                        ('Vezels', _fiber),
                      ])
                        NumberRow(
                          controller: controller,
                          label: label,
                          suffix: 'g',
                          optional: true,
                        ),
                    ],
                  ),
                  const SectionHeader(
                    'Een portie',
                    note: 'mag leeg',
                    padding: _heading,
                  ),
                  TextField(
                    controller: _servingName,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Naam van de portie',
                      hintText: 'bijvoorbeeld 1 boterham',
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  NumberCard(
                    children: [
                      NumberRow(
                        controller: _servingGrams,
                        label: 'Gewicht',
                        suffix: 'g',
                        optional: true,
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
