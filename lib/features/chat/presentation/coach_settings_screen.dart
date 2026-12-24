/// Where the coach is switched on, and where it is switched off again.
library;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../../routing/routes.dart';
import '../../prompts/domain/coach_moments.dart';
import '../../prompts/presentation/prompt_providers.dart';
import '../data/ai_client.dart';
import '../data/links.dart';
import '../domain/coach_budget.dart';
import '../domain/coach_prompt.dart';
import 'chat_providers.dart';
import '../../../core/widgets/appear.dart';

/// What today has cost: how many calls of how many, and a bar.
///
/// The bar counts calls, not questions: a question where the coach looks
/// something up in your logbook first is two calls or more, and a daily free
/// tier counts calls. A tap says so, in so many words, with the tokens: this
/// is the app's own count - no service will tell a client what is left of
/// your quota, and a bar that looked like it knew would be worse than none.
class _DailyBar extends ConsumerWidget {
  const _DailyBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final limit = ref.watch(coachDailyLimitProvider);
    final usage =
        ref.watch(coachUsageTodayProvider).value ?? CoachDayUsage.none;
    final over = usage.isOver(limit);
    final provider = ref.watch(coachProviderProvider);

    return InkWell(
      onTap: () => showAppSheet<void>(
        context: context,
        title: 'Verbruik vandaag',
        builder: (context) => Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${Formatters.amount(usage.answers, 'antwoord', 'antwoorden')}, '
                '${_tokens(usage)}.',
              ),
              const SizedBox(height: AppSpacing.md),
              Text(_window(provider)),
            ],
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Vragen', style: theme.textTheme.bodyLarge),
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  Icons.info_outline,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '${usage.requests} van $limit',
                    textAlign: TextAlign.end,
                    style: rowValueStyle(context)?.copyWith(
                      color: over ? AppColors.dangerOf(context) : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            MovingBar(
              value: usage.fractionOf(limit),
              minHeight: 5,
              borderRadius: BorderRadius.circular(3),
              backgroundColor: AppColors.trackOf(context),
              color: over
                  ? AppColors.dangerOf(context)
                  : AppColors.accentOf(context),
            ),
          ],
        ),
      ),
    );
  }

  String _tokens(CoachDayUsage usage) =>
      '${_thousands(usage.inputTokens)} tokens in, '
      '${_thousands(usage.outputTokens)} uit';

  /// A count of calls, and where the day starts, in one line.
  String _window(CoachProvider provider) => provider == CoachProvider.gemini
      ? 'Elke opzoeking in je logboek is een eigen vraag aan Google. De teller '
            'begint bij middernacht in Californië, want daar springt de '
            "gratis laag terug — hier is dat rond negen uur 's ochtends. "
            'Dit is wat de app zelf verstuurde; je echte tegoed kan niemand '
            'opvragen.'
      : 'Elke opzoeking in je logboek is een eigen vraag aan Anthropic. De '
            'teller begint bij middernacht. Dit is wat de app zelf '
            'verstuurde; je echte tegoed kan niemand opvragen.';

  static String _thousands(int value) {
    final text = '$value';
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) buffer.write('.');
      buffer.write(text[i]);
    }
    return buffer.toString();
  }
}

/// What leaves the phone with the coach, and what Google may do with it.
///
/// The second half is Google's own terms for a free key: what is sent may be
/// used to improve its products, and read by people doing that. A free coach
/// that kept quiet about that would be a promise this app does not make.
const String kCoachPrivacy =
    'De coach gebruikt internet, en werkt alleen met een sleutel van '
    'jezelf. Je vraag gaat naar Google, samen met '
    'wat de coach in je logboek opvraagt om te antwoorden; onder elk antwoord '
    'staat wat dat was. Met een gratis sleutel mag Google je vragen en de '
    'antwoorden gebruiken om zijn producten te verbeteren, en kunnen mensen '
    'ze daarvoor lezen. Zonder sleutel maakt de coach geen verbinding.';

class CoachSettingsScreen extends ConsumerStatefulWidget {
  const CoachSettingsScreen({super.key});

  @override
  ConsumerState<CoachSettingsScreen> createState() =>
      _CoachSettingsScreenState();
}

class _CoachSettingsScreenState extends ConsumerState<CoachSettingsScreen> {
  bool _testing = false;
  String? _result;

  /// A key is shown by its ends only: enough to recognise which one it is,
  /// never enough to use over someone's shoulder.
  String _masked(String key) => key.length <= 12
      ? '••••'
      : '${key.substring(0, 8)}…${key.substring(key.length - 4)}';

  /// Which service draws. Asked first, because what it needs from you after
  /// that differs: one wants a token, the other a token and an account.
  Future<void> _pickDrawingService() async {
    final picked = await showAppSheet<DrawingService>(
      context: context,
      title: 'Wie tekent?',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final provider in DrawingService.values)
            ListTile(
              leading: Icon(
                provider.needsAccount
                    ? Icons.cloud_outlined
                    : Icons.auto_awesome_outlined,
              ),
              title: Text(provider.label),
              subtitle: Text(provider.blurb),
              onTap: () => Navigator.of(context).pop(provider),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;

    // The token of the service you are leaving is no good here, and leaving it
    // behind would have the app offer to draw with the wrong one.
    await ref
        .read(databaseProvider)
        .settingsDao
        .updateSettings(
          AppSettingsTableCompanion(
            imageProvider: Value(picked.wire),
            imageApiKey: const Value(null),
            imageAccountId: const Value(null),
          ),
        );
  }

  Future<void> _enterImageAccount() async {
    final id = await promptForText(
      context,
      title: 'Cloudflare account-ID',
      hintText: 'de reeks na dash.cloudflare.com/',
      confirmLabel: 'Bewaren',
      capitalization: TextCapitalization.none,
    );
    if (id == null || !mounted) return;

    await ref
        .read(databaseProvider)
        .settingsDao
        .updateSettings(
          AppSettingsTableCompanion(
            imageAccountId: Value(id.trim().isEmpty ? null : id.trim()),
          ),
        );
  }

  Future<void> _enterImageKey() async {
    final drawnBy = ref.read(coachDrawingServiceProvider);
    final token = await promptForText(
      context,
      title: '${drawnBy.label}-token',
      hintText: drawnBy == DrawingService.huggingFace ? 'hf_...' : null,
      confirmLabel: 'Bewaren',
      capitalization: TextCapitalization.none,
    );
    if (token == null || !mounted) return;

    await ref
        .read(databaseProvider)
        .settingsDao
        .updateSettings(
          AppSettingsTableCompanion(
            imageApiKey: Value(token.trim().isEmpty ? null : token.trim()),
          ),
        );
  }

  Future<void> _removeImageKey() async {
    final ok = await confirm(
      context,
      title: 'Token verwijderen?',
      message:
          'Er wordt daarna nooit meer iets getekend. Wat al getekend is '
          'blijft staan.',
      confirmLabel: 'Verwijderen',
      destructive: true,
    );
    if (!ok || !mounted) return;

    await ref
        .read(databaseProvider)
        .settingsDao
        .updateSettings(
          const AppSettingsTableCompanion(imageApiKey: Value(null)),
        );
  }

  Future<void> _removeKey() async {
    final ok = await confirm(
      context,
      title: 'Sleutel verwijderen?',
      message:
          'De coach gaat uit en maakt daarna geen verbinding meer. Je '
          'gesprekken blijven staan.',
      confirmLabel: 'Verwijderen',
      destructive: true,
    );
    if (!ok || !mounted) return;

    await ref.read(databaseProvider).settingsDao.setApiKey(null);
    if (mounted) setState(() => _result = null);
  }

  Future<void> _test() async {
    final key = ref.read(coachApiKeyProvider);
    if (key == null) return;

    setState(() {
      _testing = true;
      _result = null;
    });
    final failure = await ref
        .read(coachControllerProvider.notifier)
        .testKey(key);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _result = failure ?? 'De sleutel werkt.';
    });
  }

  /// The models this key may use, asked of the service.
  ///
  /// Not a list this app ships: names change faster than releases do, and
  /// somebody with a key that can reach a model released last week should be
  /// able to pick it. When the list cannot be fetched - no connection, a key
  /// that is refused - the handful of names the app does know is offered
  /// instead, with the reason on screen.
  Future<void> _pickModel() async {
    final current = ref.read(coachModelProvider);
    final provider = ref.read(coachProviderProvider);
    final fallback = [
      for (final model in CoachModel.forProvider(provider))
        CoachModelInfo(
          wire: model.wire,
          label: model.label,
          description: model.description,
        ),
    ];

    final picked = await showAppSheet<String>(
      context: context,
      title: 'Welk model van ${provider.label}?',
      builder: (context) => Consumer(
        builder: (context, ref, child) {
          final models = ref.watch(coachModelsProvider);

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (models.isLoading)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: AppSpacing.sm),
                      Text('De lijst ophalen bij de dienst…'),
                    ],
                  ),
                ),
              Reveal(
                child: models.hasError
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          'De lijst kon niet opgehaald worden. '
                          '${AiClient.asCoachException(models.error!).message} '
                          'Hieronder staat wat de app zelf kent.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      )
                    : null,
              ),
              // The light Gemini 3 models first, under a heading: those are
              // the ones with room to spare in the free tier.
              for (final (heading, group) in _grouped(
                models.value?.isEmpty ?? true ? fallback : models.value!,
              )) ...[
                if (heading != null) SectionHeader(heading),
                for (final model in group)
                  ListTile(
                    leading: Icon(
                      isRecommendedModel(model.wire, model.label)
                          ? Icons.star_outline
                          : Icons.chat_bubble_outline,
                    ),
                    title: Text(model.label),
                    subtitle: Text(
                      model.wire == model.label
                          ? (model.description ?? '')
                          : model.wire,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    selected: model.wire == current,
                    onTap: () => Navigator.of(context).pop(model.wire),
                  ),
              ],
              // The list leaves out what is no chat model by its name; a
              // chat model of tomorrow with such a word in it would be gone
              // from it with nothing to be done (DECISIONS 251).
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Een andere naam intikken'),
                subtitle: const Text('Voor een model dat hier niet staat'),
                onTap: () => Navigator.of(context).pop(_ownModel),
              ),
            ],
          );
        },
      ),
    );
    if (picked == null || !mounted) return;

    var chosen = picked;
    if (picked == _ownModel) {
      final typed = await promptForText(
        context,
        title: 'Naam van het model',
        initialValue: current,
        hintText: 'zoals de dienst het noemt',
        confirmLabel: 'Bewaren',
        problem: (value) =>
            RegExp(r'^[A-Za-z0-9][A-Za-z0-9._/-]*$').hasMatch(value.trim())
            ? null
            : 'Dat is geen modelnaam: letters, cijfers, - . _ /',
      );
      if (typed == null || !mounted) return;
      chosen = typed.trim();
    }

    await ref
        .read(databaseProvider)
        .settingsDao
        .updateSettings(AppSettingsTableCompanion(chatModel: Value(chosen)));
  }

  /// What the sheet hands back for "Een andere naam intikken".
  static const String _ownModel = ':eigen naam:';

  /// The recommended ones first, then the rest, each under its own heading -
  /// unless there is nothing to recommend, in which case one unlabelled list
  /// reads better than a heading over everything.
  List<(String?, List<CoachModelInfo>)> _grouped(List<CoachModelInfo> models) {
    final recommended = [
      for (final model in models)
        if (isRecommendedModel(model.wire, model.label)) model,
    ];
    if (recommended.isEmpty) return [(null, models)];

    return [
      ('Aanbevolen', recommended),
      (
        'Alles wat je sleutel kan',
        [
          for (final model in models)
            if (!isRecommendedModel(model.wire, model.label)) model,
        ],
      ),
    ];
  }

  /// The limit is the user's own number, so it is typed rather than chosen
  /// from a list the app made up.
  Future<void> _pickLimit() async {
    final current = ref.read(coachDailyLimitProvider);
    final answer = await promptForText(
      context,
      title: 'Daglimiet',
      initialValue: '$current',
      hintText: 'aantal vragen per dag',
      confirmLabel: 'Bewaren',
      problem: (value) => (int.tryParse(value.trim()) ?? 0) > 0
          ? null
          : 'Geef een getal groter dan nul',
    );
    if (answer == null || !mounted) return;

    await _setLimit(int.parse(answer.trim()));
  }

  Future<void> _setLimit(int value) => ref
      .read(databaseProvider)
      .settingsDao
      .updateSettings(AppSettingsTableCompanion(coachDailyLimit: Value(value)));

  Future<void> _clearThreads() async {
    final ok = await confirm(
      context,
      title: 'Alle gesprekken wissen?',
      message: 'Elke vraag en elk antwoord verdwijnt van dit toestel.',
      confirmLabel: 'Wissen',
      destructive: true,
    );
    if (!ok || !mounted) return;

    await ref.read(databaseProvider).chatDao.deleteAllThreads();
    if (mounted) showMessage(context, MessageKind.removed, 'Gesprekken gewist');
  }

  ButtonStyle _danger(BuildContext context) =>
      TextButton.styleFrom(foregroundColor: AppColors.dangerOf(context));

  /// Whether the coach is on, and what there is to do about its key.
  Widget _status(BuildContext context, String? key) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: key == null
                      ? theme.colorScheme.onSurfaceVariant
                      : AppColors.successOf(context),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  key == null ? 'De coach staat uit' : 'De coach staat aan',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            key == null
                ? 'Hij werkt met een gratis sleutel van Google, van jezelf. '
                      'We helpen je hem in een paar tikken te halen.'
                : 'Je sleutel ${_masked(key)} is versleuteld bewaard, achter '
                      'je pincode.',
            style: muted,
          ),
          const SizedBox(height: AppSpacing.md),
          // The guided way, also for replacing one: a bare field was all
          // there was, and it asked for something most people did not know
          // how to get.
          Swap(
            shown: key == null,
            child: key == null
                ? FilledButton(
                    onPressed: () => context.push(Routes.coachKey),
                    child: const Text('Coach aanzetten'),
                  )
                :
                  // A second line when the two do not fit on one: in a row they
                  // ran off the edge of a narrow phone with a large font.
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      OutlinedButton(
                        onPressed: _testing ? null : _test,
                        child: Text(_testing ? 'Testen…' : 'Sleutel testen'),
                      ),
                      OutlinedButton(
                        onPressed: () => context.push(Routes.coachKeyPaste),
                        child: const Text('Vervangen'),
                      ),
                    ],
                  ),
          ),
          Reveal(
            child: switch (_result) {
              final result? when key != null => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  Text(result, style: muted),
                ],
              ),
              _ => null,
            },
          ),
        ],
      ),
    );
  }

  /// What leaves the phone, with Google's own words for whoever wants them,
  /// and FitLog's policy.
  Future<void> _privacy() {
    final opener = ref.read(linkOpenerProvider);
    return showAppSheet<void>(
      context: context,
      title: 'Wat gaat er naar Google?',
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(kCoachPrivacy),
            if (opener != null) ...[
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton(
                onPressed: () => opener.open(kGeminiTermsUrl),
                child: const Text('Voorwaarden van Google'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: () => opener.openOver(kPrivacyUrl),
                child: const Text('Privacyverklaring'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final apiKey = ref.watch(coachApiKeyProvider);
    final limit = ref.watch(coachDailyLimitProvider);
    final imageKey = ref.watch(coachImageKeyProvider);
    final drawnBy = ref.watch(coachDrawingServiceProvider);
    final imageAccount = ref.watch(coachImageAccountProvider);
    final withEquipment = ref.watch(coachImageEquipmentProvider);
    final threads = ref.watch(chatThreadsProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('AI-coach')),
      body: SettingsList(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: _status(context, apiKey),
          ),
          Reveal(
            child: apiKey != null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader('Verbruik vandaag'),
                      const _DailyBar(),
                      PickRow<int>(
                        title: 'Daglimiet',
                        subtitle: 'Je eigen plafond',
                        values: {
                          ...const [100, 250, 500, 1000],
                          limit,
                        }.toList()..sort(),
                        label: (v) => '$v',
                        selected: limit,
                        onChanged: _setLimit,
                        other: 'Ander aantal',
                        onOther: _pickLimit,
                      ),
                      const SectionHeader('Wat de coach over je weet'),
                      const _MemoryTile(),
                      const _ProfileSwitch(),
                      const _HealthSwitch(),
                      const SectionHeader('Werking'),
                      const _PromptsTile(),
                      ListTile(
                        title: const Text('Model'),
                        subtitle: Text(ref.watch(coachModelLabelProvider)),
                        trailing: const RowArrow(),
                        onTap: _pickModel,
                      ),
                      // Drawing is switched off for the app, and then none of this is
                      // shown - not even to someone who still has a token stored.
                      Reveal(
                        child: ref.watch(imageGenerationProvider)
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const SectionHeader('Afbeeldingen'),
                                  const Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      AppSpacing.lg,
                                      0,
                                      AppSpacing.lg,
                                      AppSpacing.sm,
                                    ),
                                    child: InfoBanner(
                                      icon: Icons.auto_awesome,
                                      message:
                                          'Met een eigen token kan je bij een oefening een '
                                          'illustratie laten tekenen. Alleen daar, en nergens '
                                          'anders: elke tekening kost tegoed. Kies eerst wie er '
                                          'tekent; zonder token wordt er nooit iets getekend.',
                                    ),
                                  ),
                                  // First who draws, then what they need from you. The two services
                                  // ask for different things, so asking before the choice is made is
                                  // asking for the wrong thing.
                                  ListTile(
                                    leading: const Icon(Icons.palette_outlined),
                                    title: Text(drawnBy.label),
                                    subtitle: Text(drawnBy.blurb),
                                    trailing: const RowArrow(),
                                    onTap: _pickDrawingService,
                                  ),
                                  Reveal(
                                    child: drawnBy.needsAccount
                                        ? ListTile(
                                            leading: const Icon(
                                              Icons.badge_outlined,
                                            ),
                                            title: Text(
                                              imageAccount ??
                                                  'Nog geen account-ID',
                                            ),
                                            subtitle: const Text(
                                              'Staat in de URL van je Cloudflare-dashboard.',
                                            ),
                                            trailing: const RowArrow(),
                                            onTap: _enterImageAccount,
                                          )
                                        : null,
                                  ),
                                  ListTile(
                                    leading: const Icon(Icons.brush_outlined),
                                    title: Text(
                                      imageKey == null
                                          ? 'Nog geen token'
                                          : _masked(imageKey),
                                    ),
                                    subtitle: Text(
                                      imageKey == null
                                          ? switch (drawnBy) {
                                              DrawingService.huggingFace =>
                                                'Maak er een in je Hugging Face-account, bij Access '
                                                    'Tokens',
                                              DrawingService.cloudflare =>
                                                'Maak er een bij Cloudflare, met de rechten Workers '
                                                    'AI Read en Edit',
                                            }
                                          : 'Bewaard naast je andere sleutel, achter je pincode.',
                                    ),
                                    trailing: const RowArrow(),
                                    onTap: _enterImageKey,
                                  ),
                                  // What a drawing may attempt, which is a matter of taste as much
                                  // as of accuracy: kit that is drawn wrong is worse than kit that
                                  // is left out, but an exercise without its bar can read as a
                                  // different exercise. So it is yours to set, not ours to decide.
                                  SwitchListTile(
                                    secondary: const Icon(Icons.fitness_center),
                                    title: const Text('Materiaal mee tekenen'),
                                    subtitle: Text(
                                      withEquipment
                                          ? 'De tekening probeert de stang, kabel of machine erbij '
                                                'te zetten. Die klopt niet altijd.'
                                          : 'Alleen de houding, met lege handen. Wat er niet in '
                                                'staat, kan ook niet fout staan.',
                                    ),
                                    value: withEquipment,
                                    onChanged: (value) => ref
                                        .read(databaseProvider)
                                        .settingsDao
                                        .updateSettings(
                                          AppSettingsTableCompanion(
                                            imageEquipment: Value(value),
                                          ),
                                        ),
                                  ),
                                  Reveal(
                                    child: imageKey != null
                                        ? Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.lg,
                                            ),
                                            child: TextButton.icon(
                                              onPressed: _removeImageKey,
                                              icon: const Icon(
                                                Icons.delete_outline,
                                              ),
                                              label: const Text(
                                                'Token verwijderen',
                                              ),
                                            ),
                                          )
                                        : null,
                                  ),
                                ],
                              )
                            : null,
                      ),
                    ],
                  )
                : null,
          ),
          const SectionHeader('Privacy'),
          ListTile(
            title: const Text('Wat gaat er naar Google?'),
            subtitle: const Text('Je vraag en wat de coach opzoekt'),
            trailing: const RowArrow(),
            onTap: _privacy,
          ),
          Reveal(
            child: apiKey != null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        title: const Text('Gesprekken'),
                        subtitle: Text(
                          threads.isEmpty
                              ? 'Nog geen, ze blijven op dit toestel'
                              : '${threads.length}, bewaard op dit toestel',
                        ),
                        trailing: const RowArrow(),
                        onTap: () => context.go(Routes.chat),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.lg,
                          AppSpacing.md,
                          0,
                        ),
                        child: Column(
                          children: [
                            Reveal(
                              child: threads.isNotEmpty
                                  ? TextButton(
                                      style: _danger(context),
                                      onPressed: _clearThreads,
                                      child: const Text(
                                        'Alle gesprekken wissen',
                                      ),
                                    )
                                  : null,
                            ),
                            TextButton(
                              style: _danger(context),
                              onPressed: _removeKey,
                              child: const Text('Sleutel verwijderen'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// The way to the geplande prompts, with the ones that are on.
class _PromptsTile extends ConsumerWidget {
  const _PromptsTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = [
      for (final prompt
          in ref.watch(momentPromptsProvider).value ?? const <MomentPrompt>[])
        if (prompt.enabled) prompt.moment.title,
    ];
    return ListTile(
      title: const Text('Geplande prompts'),
      subtitle: Text(on.isEmpty ? 'Alles uit' : 'Aan: ${on.join(', ')}'),
      trailing: const RowArrow(),
      onTap: () => context.push(Routes.coachPrompts),
    );
  }
}

/// Where the coach's memory is: on or off, and how many notes.
class _MemoryTile extends ConsumerWidget {
  const _MemoryTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(settingsProvider).value?.coachMemory ?? true;
    final count = ref.watch(coachNotesProvider).value?.length ?? 0;
    return ListTile(
      title: const Text('Geheugen'),
      subtitle: Text(
        !on
            ? 'Uit'
            : 'Aan, ${Formatters.amount(count, 'ding', 'dingen')} onthouden',
      ),
      trailing: const RowArrow(),
      onTap: () => context.push(Routes.coachMemory),
    );
  }
}

/// Whether what Profiel says about you goes to the coach: your age, sex and
/// height with every question, and where you train when it picks exercises.
///
/// Says what exactly would go, so switching it on is a choice about these
/// facts and not about something vague called "profile". They are filled in
/// on Profiel; here is only whether the coach may see them.
class _ProfileSwitch extends ConsumerWidget {
  const _ProfileSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    final on = settings?.coachSeesProfile ?? false;
    final gym = settings?.coachGym?.trim();
    final hasGym = gym != null && gym.isNotEmpty;
    final profile = ref.watch(userProfileProvider).value;
    final about = profile == null
        ? null
        : describeProfile(
            now: DateTime.now(),
            birthDate: switch (profile.birthDate) {
              final at? => DateTime.fromMillisecondsSinceEpoch(at),
              null => null,
            },
            sex: Sex.fromWire(profile.sex),
            heightCm: profile.heightCm,
          );

    return SwitchListTile(
      title: const Text('Je profiel delen'),
      subtitle: Text(switch ((about, hasGym, on)) {
        (null, false, _) =>
          'Nog niets ingevuld. Dat doe je bij Profiel, onder Gegevens.',
        (_, _, true) => [
          if (about != null) 'Gaat mee met elke vraag: $about.',
          if (hasGym) 'Waar je traint, zoekt hij op als hij oefeningen kiest.',
        ].join(' '),
        (_, _, false) =>
          'Zou meegaan: ${[?about, if (hasGym) 'waar je traint'].join(', en ')}. '
              'Nu kent de coach alleen je naam.',
      }),
      value: on,
      onChanged: (value) => ref
          .read(databaseProvider)
          .settingsDao
          .updateSettings(
            AppSettingsTableCompanion(coachSeesProfile: Value(value)),
          ),
    );
  }
}

/// Whether the coach may read what came in through Health Connect.
///
/// Off until switched on, and switching it on says first where it goes: a
/// night or a heart rate is health data, and on a free key Google may read
/// what the coach sends (DECISIONS 212).
class _HealthSwitch extends ConsumerWidget {
  const _HealthSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(settingsProvider).value?.coachSeesHealth ?? false;

    Future<void> set(bool value) => ref
        .read(databaseProvider)
        .settingsDao
        .updateSettings(
          AppSettingsTableCompanion(coachSeesHealth: Value(value)),
        );

    return SwitchListTile(
      title: const Text('Gezondheidsgegevens delen met de coach'),
      subtitle: Text(
        on
            ? 'Uit Health Connect zoekt hij op wat hij nodig heeft, en je '
                  'supplementen'
            : 'Uit. Wat uit Health Connect komt en je supplementen ziet de '
                  'coach niet',
      ),
      value: on,
      onChanged: (value) async {
        if (!value) return set(false);
        final agreed = await confirm(
          context,
          title: 'Delen met de coach?',
          message:
              'Vraag je de coach iets, dan mag hij je nachten, HRV, '
              'rusthartslag, stappen en loop- en fietssessies uit Health '
              'Connect opzoeken, en je supplementen. Wat hij opzoekt, gaat met je vraag naar '
              'Google, en staat onder het antwoord. Met een gratis sleutel mag '
              'Google het gebruiken om zijn producten te verbeteren. Je kan '
              'dit altijd weer uitzetten.',
          confirmLabel: 'Delen',
        );
        if (agreed) await set(true);
      },
    );
  }
}
