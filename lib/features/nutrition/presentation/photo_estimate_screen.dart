import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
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
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ask_sheet.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/fit_camera_view.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/step_page.dart';
import '../../chat/data/ai_client.dart' show AiClient, CoachProvider;
import '../../chat/data/links.dart' show kGeminiTermsUrl, kPrivacyUrl;
import '../../chat/presentation/chat_providers.dart';
import '../data/photo_estimator.dart';
import '../domain/nutrition_format.dart';
import '../domain/photo_estimate.dart';
import 'entry_sheet.dart';
import '../../../core/widgets/appear.dart';

part 'photo_estimate_screen.g.dart';

/// The long edge a plate is sent at: the coach's own (DECISIONS 324).
const int kPlateLongEdge = 768;

/// A label is small print: sent sharper (DECISIONS 329).
const int kLabelLongEdge = 1280;

@riverpod
PhotoEstimator photoEstimator(Ref ref) => PhotoEstimator(
  db: ref.watch(databaseProvider),
  // Not the counted client: the estimator counts the request itself, in
  // the same transaction as the check of the limit.
  newClient: (key, provider) => AiClient(apiKey: key, provider: provider),
  model: ref.watch(coachModelProvider),
);

/// Whether the photo button is there: nutrition on and a key for the coach.
@riverpod
bool photoEstimateAvailable(Ref ref) =>
    ref.watch(coachEnabledProvider) &&
    ref.watch(coachProviderProvider) == CoachProvider.gemini;

/// Takes a photo with FitLog's own camera - its gallery button a tap away -
/// or with [from] gallery picks one, and gives it back scaled down, upright
/// and without the camera's metadata. The file is gone by then, whatever
/// happened. Null when you backed out or it could not be read (DECISIONS
/// 341).
Future<Uint8List?> pickPlate(
  BuildContext context, {
  ImageSource? from,
  int longEdge = kPlateLongEdge,
  String title = 'Foto van je eten',
  String? hint,
}) async {
  final String? path;
  if (from == ImageSource.gallery) {
    try {
      // No maxWidth: scaling in the picker leaves a second copy in the cache.
      path = (await ImagePicker().pickImage(source: ImageSource.gallery))?.path;
    } on PlatformException {
      if (context.mounted) {
        showMessage(
          context,
          MessageKind.failed,
          'De foto kon niet gekozen worden',
        );
      }
      return null;
    }
  } else {
    path = await takeFitPhoto(context, title: title, hint: hint, frame: true);
  }
  if (path == null) return null;
  try {
    return await preparePhoto(path, longEdge: longEdge);
  } on Object {
    if (context.mounted) {
      showMessage(
        context,
        MessageKind.failed,
        'Die foto kon niet gelezen worden',
      );
    }
    return null;
  }
}

/// Prepares a photo for Gemini: [preparePhoto], or a fake in the tests.
final photoPreparerProvider =
    Provider<Future<Uint8List> Function(String path, int longEdge)>(
      (ref) =>
          (path, longEdge) => preparePhoto(path, longEdge: longEdge),
    );

/// The photo at [path], scaled down, upright and without the camera's
/// metadata; the file itself is gone afterwards, whatever happened. For a
/// photo from the picker and from FitLog's own camera alike.
Future<Uint8List> preparePhoto(
  String path, {
  int longEdge = kPlateLongEdge,
}) async {
  try {
    final bytes = await File(path).readAsBytes();
    final scaled = await compute(
      (Uint8List b) => PhotoStore.processBytes(b, maxLongEdge: longEdge),
      bytes,
    );
    // The colour profile too: it can name the camera or the app.
    return stripJpegMetadata(scaled, colourProfile: true);
  } finally {
    await forgetPickedCopy(path);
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
    this.scan = false,
  });

  /// Scaled down and without metadata; kept in memory only.
  final Uint8List photo;
  final int day;
  final Meal meal;

  /// *Scan* was tapped under FitLog's camera already: the estimate starts
  /// at once, after the agreement the first time (DECISIONS 340).
  final bool scan;

  @override
  ConsumerState<PhotoEstimateScreen> createState() =>
      _PhotoEstimateScreenState();
}

class _PhotoEstimateScreenState extends ConsumerState<PhotoEstimateScreen> {
  late Meal _meal = widget.meal;

  /// Set on the tap itself, before anything is awaited: a second tap
  /// starts nothing.
  bool _working = false;
  bool _busy = false;
  bool _saving = false;
  String? _error;
  PhotoEstimate? _estimate;
  List<PhotoItem> _items = const [];

  @override
  void initState() {
    super.initState();
    if (widget.scan) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _estimateIt();
      });
    }
  }

  Future<bool> _agreed() async {
    final db = ref.read(databaseProvider);
    if ((await db.settingsDao.getSettings()).nutritionPhotoOk) return true;
    if (!mounted) return false;
    final ok = await confirmPhoto(context, ref);
    if (!ok) return false;
    await db.settingsDao.updateSettings(
      const AppSettingsTableCompanion(nutritionPhotoOk: Value(true)),
    );
    return true;
  }

  Future<void> _estimateIt() async {
    if (_working) return;
    _working = true;
    try {
      // The agreement first, then the spinner: not one turning behind it.
      if (!await _agreed() || !mounted) return;
      setState(() {
        _busy = true;
        _error = null;
      });
      final estimate = await ref
          .read(photoEstimatorProvider)
          .estimate(
            widget.photo,
            // Not only mounted: a screen on its way out is still mounted
            // while its route is already gone.
            stillWanted: () =>
                mounted && (ModalRoute.of(context)?.isCurrent ?? false),
          );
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
      _working = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeGrams(int index) async {
    final item = _items[index];
    final result = await showKeypadSheet(
      context: context,
      kind: KeypadFieldKind.distance,
      title: item.name,
      unitLabel: 'g',
      initialValue: KeypadValue(fieldNumber(item.grams)),
      steps: const [10, 50],
      replace: true,
    );
    final grams = result?.number;
    if (grams == null || !mounted) return;
    if (grams < kPhotoMinGrams || grams > kPhotoMaxGrams) {
      showMessage(context, MessageKind.info, 'Kies tussen 1 en 5000 g');
      return;
    }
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
    showMessage(
      context,
      MessageKind.done,
      'Toegevoegd bij ${_meal.label.toLowerCase()}',
    );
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
      // The one thing to do, always in reach: at 360 dp and large text the
      // photo and the words fill the screen.
      bottomNavigationBar: estimate != null
          ? null
          : BottomButtons(
              children: [
                Reveal(
                  child: switch (_error) {
                    final error? => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(
                        error,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                    _ => null,
                  },
                ),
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
              ],
            ),
      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.lg,
        ),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Image.memory(
              widget.photo,
              height: 240,
              // Contain, not cover: what is sent is shown whole.
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (context, _, _) => const SizedBox(
                height: 200,
                child: Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (estimate == null) ...[
            Loose(
              child: Text(
                'Deze foto gaat naar Google Gemini, met jouw sleutel, en telt '
                'als een vraag aan de coach. $kPhotoTerms',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ] else ...[
            Loose(
              child: Text(
                'Schatting door AI, kan er flink naast zitten, '
                '${estimate.confidenceLabel}',
                style: theme.textTheme.titleSmall,
              ),
            ),
            if (estimate.cut)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Loose(
                  child: Text(
                    'Gemini noemde meer dan $kPhotoMaxItems onderdelen; de '
                    'eerste $kPhotoMaxItems staan hier. Voeg toe wat ontbreekt.',
                    style: muted,
                  ),
                ),
              ),
            if (estimate.note case final note?)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Loose(child: Text(note, style: muted)),
              ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: EdgeInsets.zero,
              child: RowList(
                inset: AppSpacing.lg,
                children: [
                  for (final (i, item) in _items.indexed)
                    ListTile(
                      title: Text(item.name),
                      subtitle: Text(
                        [
                          if (item.grams > 0) '${gramsNumber(item.grams)} g',
                          kcalLabel(item.macros.kcal),
                          'eiwit ${entryMacro(item.macros.protein)}',
                        ].join(', '),
                      ),
                      onTap: item.grams > 0 ? () => _changeGrams(i) : null,
                      trailing: IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: '${item.name} schrappen',
                        onPressed: () =>
                            setState(() => _items = [..._items]..removeAt(i)),
                      ),
                    ),
                  ListTile(
                    leading: const Icon(Icons.add),
                    title: const Text('Onderdeel toevoegen'),
                    onTap: _addItem,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Loose(
              child: Text(
                'Samen ${kcalLabel(total.kcal)}, eiwit ${macroLabel(total.protein)}',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            MealField(meal: _meal, onChanged: (m) => setState(() => _meal = m)),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _items.isEmpty || _saving ? null : _save,
              child: Text('Toevoegen aan ${_meal.label}'),
            ),
          ],
          Reveal(
            child: switch (_error) {
              final error? when estimate != null => Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Text(
                  error,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
              _ => null,
            },
          ),
        ],
      ),
    );
  }
}

/// What Google may do with a photo: the same words in the agreement and
/// on the screen before sending.
const String kPhotoTerms =
    'Wat Google ermee mag, hangt af van je sleutel en waar je woont: met een '
    'gratis sleutel mag Google ze volgens zijn voorwaarden gebruiken om zijn '
    'diensten te verbeteren; in de EER, Zwitserland en het VK gelden andere '
    'voorwaarden. FitLog bewaart de foto niet, ook niet als je daarna niets '
    'toevoegt - maar Google heeft ze dan wel gekregen.';

/// The agreement for a photo, the first time (DECISIONS 324), with Google's
/// terms and FitLog's policy a tap away.
Future<bool> confirmPhoto(BuildContext context, WidgetRef ref) async {
  final opener = ref.read(linkOpenerProvider);
  final ok = await ask<bool>(
    context,
    builder: (context) => AskSheet(
      title: 'Foto naar Google?',
      answers: [
        AskButton('Akkoord', onPressed: () => Navigator.of(context).pop(true)),
        AskButton(
          'Annuleren',
          weight: AskWeight.plain,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Voor een schatting gaat je foto naar Google Gemini, met je '
            'eigen sleutel; verder niets: geen gesprek, niets uit je '
            'logboek. $kPhotoTerms\n\n'
            'Je kan dit intrekken onder Instellingen → Voeding.',
          ),
          if (opener != null)
            Wrap(
              children: [
                TextButton(
                  onPressed: () => opener.open(kGeminiTermsUrl),
                  child: const Text('Voorwaarden van Google'),
                ),
                TextButton(
                  onPressed: () => opener.openOver(kPrivacyUrl),
                  child: const Text('Privacyverklaring'),
                ),
              ],
            ),
        ],
      ),
    ),
  );
  return ok ?? false;
}
