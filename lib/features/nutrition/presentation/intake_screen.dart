import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition_targets.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/step_page.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../chat/presentation/coach_session.dart';
import '../data/intake.dart';
import '../domain/nutrition_format.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/appear.dart';

/// The intake of Voeding: what FitLog knows of you, filled in and yours to
/// correct, and then your daily targets, worked out - or why not
/// (DECISIONS 327). Nothing is written until Overnemen, Vraag de coach or
/// Overslaan.
class IntakeScreen extends ConsumerStatefulWidget {
  const IntakeScreen({super.key});

  @override
  ConsumerState<IntakeScreen> createState() => _IntakeScreenState();
}

class _IntakeScreenState extends ConsumerState<IntakeScreen> {
  final _pages = PageController();
  IntakeAnswers? _a;
  int _page = 0;
  bool _saving = false;

  final _height = TextEditingController();
  final _weight = TextEditingController();

  /// The fields as filled in: untouched, the metric value stays exact -
  /// 120 cm shown as 47.2 inch is not read back as 119.9 cm.
  String _heightShown = '';
  String _weightShown = '';

  static const _count = 6;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final answers = await loadIntake(
      ref.read(databaseProvider),
      DateTime.now(),
    );
    if (!mounted) return;
    final f = ref.read(formattersProvider);
    _height.text = answers.heightCm == null
        ? ''
        : fieldNumber(f.toDisplayLength(answers.heightCm!));
    _weight.text = answers.weightKg == null
        ? ''
        : fieldNumber(f.toDisplayWeight(answers.weightKg!));
    _heightShown = _height.text;
    _weightShown = _weight.text;
    setState(() => _a = answers);
  }

  @override
  void dispose() {
    _pages.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  /// Reads the fields back in metric.
  void _readFields() {
    final f = ref.read(formattersProvider);
    final a = _a!;
    if (_height.text != _heightShown) {
      final h = parseNutritionNumber(_height.text, above0: true);
      a.heightCm = h == null ? null : f.fromDisplayLength(h);
      _heightShown = _height.text;
    }
    if (_weight.text != _weightShown) {
      final w = parseNutritionNumber(_weight.text, above0: true);
      a.weightKg = w == null ? null : f.fromDisplayWeight(w);
      _weightShown = _weight.text;
    }
  }

  bool get _pageValid {
    final a = _a!;
    return switch (_page) {
      1 =>
        a.sex != null &&
            a.birthDate != null &&
            parseNutritionNumber(_height.text, above0: true) != null &&
            parseNutritionNumber(_weight.text, above0: true) != null,
      2 => a.expecting != null && a.worry != null,
      _ => true,
    };
  }

  void _next() {
    _readFields();
    FocusScope.of(context).unfocus();
    if (_page < _count - 1) {
      _pages.nextPage(
        duration: AppMotion.of(context, AppMotion.move),
        curve: AppMotion.moveCurve,
      );
    }
  }

  Future<void> _skip() async {
    if (_saving) return;
    setState(() => _saving = true);
    await skipIntake(ref.read(databaseProvider));
    if (mounted) context.pop();
  }

  Future<void> _finish({required bool withTargets}) async {
    if (_saving) return;
    setState(() => _saving = true);
    final now = DateTime.now();
    final a = _a!;
    await saveIntake(
      ref.read(databaseProvider),
      a,
      targets: withTargets ? a.targets(now) : null,
      now: now,
    );
    if (!mounted) return;
    showMessage(
      context,
      MessageKind.done,
      withTargets ? 'Je doelen staan klaar.' : 'Bewaard, zonder doel',
    );
    context.pop();
  }

  Future<void> _askCoach() async {
    if (_saving) return;
    final coach = ref.read(coachControllerProvider.notifier);
    // Checked before anything is saved or a conversation made.
    final blocked = await coach.intakeBlocker();
    if (!mounted) return;
    if (blocked != null) {
      showMessage(context, MessageKind.failed, blocked);
      return;
    }
    setState(() => _saving = true);
    final now = DateTime.now();
    final a = _a!;
    final t = a.targets(now)!;
    // Your answers are kept as with Overnemen, without targets: the coach's
    // card sets those, and only those it names (DECISIONS 327).
    await saveIntake(ref.read(databaseProvider), a, now: now);
    final question = [
      'Ik vulde de intake van Voeding in. Kijk mee naar mijn doelen per dag '
          'en stel ze voor met propose_nutrition_targets.',
      'Leeftijd ${a.ageAt(now)}, ${a.sex?.label.toLowerCase() ?? 'geslacht niet gezegd'}, '
          '${a.heightCm!.round()} cm, ${a.weightKg!.toStringAsFixed(1)} kg.',
      'Training: ${a.training.label}; buiten de gym: '
          '${a.activity.label.toLowerCase()}; doel: ${t.goal.label.toLowerCase()}.',
      'FitLog rekende: rust ${t.restingKcal.round()} kcal, factor '
          '${t.factor.toStringAsFixed(2)}, onderhoud ${t.maintenanceKcal.round()} '
          'kcal, doel ${t.kcal.round()} kcal, eiwit ${t.protein.round()} g, '
          'koolhydraten ${t.carbs.round()} g, vet ${t.fat.round()} g.',
    ].join('\n');
    final thread = await ref
        .read(coachControllerProvider.notifier)
        .askIntake(question);
    if (!mounted) return;
    if (thread == null) {
      setState(() => _saving = false);
      showMessage(
        context,
        MessageKind.info,
        'De coach ziet je voeding pas als je gezondheidsgegevens deelt',
      );
      return;
    }
    ref.read(coachSessionControllerProvider.notifier).show(thread);
    context.go(Routes.chat);
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Voeding'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _skip,
            child: const Text('Overslaan'),
          ),
        ],
      ),
      body: Arriving(
        child: a == null
            ? const PageLoading()
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      kPageInset,
                      AppSpacing.sm,
                      kPageInset,
                      0,
                    ),
                    child: StepBars(step: _page + 1, of: _count),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _pages,
                      physics: const NeverScrollableScrollPhysics(),
                      onPageChanged: (p) => setState(() => _page = p),
                      children: [
                        _welcome(context),
                        _aboutYou(context, a),
                        _health(context, a),
                        _training(context, a),
                        _goal(context, a),
                        _result(context, a),
                      ],
                    ),
                  ),
                  if (_page < _count - 1)
                    BottomButtons(
                      children: [
                        FilledButton(
                          onPressed: _pageValid ? _next : null,
                          child: Text(_page == 0 ? 'Beginnen' : 'Volgende'),
                        ),
                        if (_page > 0)
                          TextButton(
                            onPressed: () => _pages.previousPage(
                              duration: AppMotion.of(context, AppMotion.move),
                              curve: AppMotion.moveCurve,
                            ),
                            child: const Text('Terug'),
                          ),
                      ],
                    ),
                ],
              ),
      ),
    );
  }

  Widget _scroll(List<Widget> children) => ListView(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.lg,
    ),
    children: children,
  );

  /// A page with what you can do with it at the bottom of the screen.
  Widget _pinned(List<Widget> children, List<Widget> buttons) => Column(
    children: [
      Expanded(child: _scroll(children)),
      BottomButtons(children: buttons),
    ],
  );

  Widget _title(BuildContext context, String text, [String? sub]) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageTitle(text),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                sub,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// A question on the page, above what you can answer.
  Widget _question(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      0,
      AppSpacing.md,
      AppSpacing.sm,
    ),
    child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
  );

  Widget _welcome(BuildContext context) => _scroll([
    _title(
      context,
      'Je doelen per dag',
      'Een paar vragen, en FitLog rekent uit hoeveel kcal, eiwit, '
          'koolhydraten en vet bij je passen. Wat FitLog al van je weet, '
          'staat al ingevuld: kijk het na. Het blijft een schatting, en je '
          'kan alles later aanpassen.',
    ),
  ]);

  Widget _aboutYou(BuildContext context, IntakeAnswers a) {
    final f = ref.read(formattersProvider);
    final now = DateTime.now();
    return _scroll([
      _title(context, 'Over jou'),
      PickerField(
        label: 'Geslacht',
        text: a.sex?.label ?? 'Niet ingevuld',
        muted: a.sex == null,
        onTap: () async {
          final picked = await pickSex(context, current: a.sex);
          if (picked != null) setState(() => a.sex = picked);
        },
      ),
      const SizedBox(height: AppSpacing.sm),
      PickerField(
        label: 'Geboortedatum',
        text: a.birthDate == null
            ? 'Niet ingevuld'
            : '${a.birthDate!.day}/${a.birthDate!.month}/${a.birthDate!.year}'
                  ', ${a.ageAt(now)} jaar',
        muted: a.birthDate == null,
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: a.birthDate ?? DateTime(now.year - 30),
            firstDate: DateTime(now.year - 110),
            lastDate: now,
          );
          if (picked != null) setState(() => a.birthDate = picked);
        },
      ),
      const SizedBox(height: AppSpacing.sm),
      NumberCard(
        children: [
          NumberRow(
            controller: _height,
            label: 'Lengte',
            suffix: f.lengthUnitLabel,
            onChanged: (_) => setState(() {}),
          ),
          NumberRow(
            controller: _weight,
            label: 'Gewicht',
            suffix: f.weightUnitLabel,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    ]);
  }

  Widget _yesNo(String question, bool? value, ValueChanged<bool> onChanged) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _question(context, question),
            ChoiceBar<bool?>(
              values: const [false, true],
              selected: value,
              label: (yes) => yes! ? 'Ja' : 'Nee',
              onChanged: (yes) => onChanged(yes!),
            ),
          ],
        ),
      );

  Widget _health(BuildContext context, IntakeAnswers a) => _scroll([
    _title(
      context,
      'Twee vragen',
      'In die gevallen rekent FitLog geen doel uit. Je kan alles wel '
          'bijhouden.',
    ),
    _yesNo(
      'Ben je zwanger, of geef je borstvoeding?',
      a.expecting,
      (v) => setState(() => a.expecting = v),
    ),
    _yesNo(
      'Heb je nu of vroeger een eetstoornis, of maak je je zorgen over wat '
      'je eet?',
      a.worry,
      (v) => setState(() => a.worry = v),
    ),
  ]);

  /// One of a few, as rows in a card with a mark at the chosen one.
  Widget _options<T>({
    required List<T> values,
    required T selected,
    required String Function(T value) title,
    String? Function(T value)? subtitle,
    bool Function(T value)? enabled,
    required ValueChanged<T> onChanged,
  }) {
    final colours = Theme.of(context).colorScheme;
    return AppCard(
      padding: EdgeInsets.zero,
      child: RowList(
        inset: AppSpacing.lg,
        children: [
          for (final value in values)
            Semantics(
              inMutuallyExclusiveGroup: true,
              checked: value == selected,
              child: ListTile(
                enabled: enabled?.call(value) ?? true,
                title: Text(title(value)),
                subtitle: switch (subtitle?.call(value)) {
                  final text? => Text(text),
                  null => null,
                },
                trailing: Icon(
                  value == selected
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  color: value == selected
                      ? colours.primary
                      : colours.onSurfaceVariant,
                ),
                onTap: () => onChanged(value),
              ),
            ),
        ],
      ),
    );
  }

  Widget _training(BuildContext context, IntakeAnswers a) {
    final suggested = TrainingBand.of(a.perWeek);
    return _scroll([
      _title(
        context,
        'Hoe vaak train je?',
        'Volgens je logboek de laatste vier weken: '
            '${a.perWeek.toStringAsFixed(1).replaceAll('.', ',')} keer per week.',
      ),
      _options(
        values: TrainingBand.values,
        selected: a.training,
        title: (band) => band.label,
        subtitle: (band) => band == suggested ? 'Volgens je logboek' : null,
        onChanged: (v) => setState(() => a.training = v),
      ),
      const SectionHeader(
        'En buiten de gym?',
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xl,
          AppSpacing.md,
          AppSpacing.sm,
        ),
      ),
      _options(
        values: DailyActivity.values,
        selected: a.activity,
        title: (activity) => activity.label,
        subtitle: (activity) => activity.description,
        onChanged: (v) => setState(() => a.activity = v),
      ),
    ]);
  }

  Widget _goal(BuildContext context, IntakeAnswers a) {
    final w = a.weightKg;
    final h = a.heightCm;
    final canLose = w == null || h == null || canAimToLose(w, h);
    if (!canLose && a.goal == NutritionGoal.lose) a.goal = NutritionGoal.keep;
    return _scroll([
      _title(context, 'Wat wil je?'),
      _options(
        values: NutritionGoal.values,
        selected: a.goal,
        title: (goal) => goal.label,
        subtitle: (goal) => goal == NutritionGoal.lose && !canLose
            ? 'Niet met een BMI onder 18,5'
            : null,
        enabled: (goal) => goal != NutritionGoal.lose || canLose,
        onChanged: (v) => setState(() => a.goal = v),
      ),
    ]);
  }

  Widget _result(BuildContext context, IntakeAnswers a) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final why = a.noTarget(now);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (why != null) {
      return _pinned(
        [
          _title(context, 'Geen doel'),
          Loose(child: Text(why, style: theme.textTheme.bodyLarge)),
        ],
        [
          FilledButton(
            onPressed: _saving ? null : () => _finish(withTargets: false),
            child: const Text('Naar je logboek'),
          ),
        ],
      );
    }
    final t = a.targets(now)!;
    final settings = ref.watch(settingsProvider).value;
    // Not as a way round a safety rule: only when nothing was changed for
    // your safety (DECISIONS 327).
    final coach =
        a.coachMay(now) &&
        ref.watch(coachEnabledProvider) &&
        (settings?.trackNutrition ?? false) &&
        (settings?.coachSeesHealth ?? false);
    return _pinned(
      [
        _title(context, 'Je doelen per dag'),
        Loose(child: BigNumber.of(kcalLabel(t.kcal))),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          padding: EdgeInsets.zero,
          child: RowList(
            inset: AppSpacing.lg,
            children: [
              for (final (name, grams) in [
                ('Eiwit', t.protein),
                ('Koolhydraten', t.carbs),
                ('Vet', t.fat),
              ])
                LooseRow(
                  title: name,
                  value: '${gramsNumber(grams)} g',
                  inset: AppSpacing.lg,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (t.goal != a.goal)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Text(
              'Afvallen is met deze cijfers niet zinvol: dit is wat je '
              'verbruikt.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        if (t.floored)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Text(
              'Dat is laag: houd het niet langer dan een paar weken vol zonder '
              'begeleiding.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          childrenPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
          ),
          title: const Text('Zo komen we eraan'),
          children: [
            Text(
              'Rustverbruik (Mifflin-St Jeor): ${t.restingKcal.round()} kcal. '
              'Maal ${t.factor.toStringAsFixed(2).replaceAll('.', ',')} voor je '
              'training en je dag: ${t.maintenanceKcal.round()} kcal om op '
              'gewicht te blijven. ${switch (t.goal) {
                NutritionGoal.lose => 'Min 20 % om af te vallen.',
                NutritionGoal.keep => '',
                NutritionGoal.gain => 'Plus 10 % om aan te komen.',
              }} Eiwit per kilo lichaamsgewicht, vet een kwart van de kcal, '
              'koolhydraten de rest.',
              style: muted,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
        Loose(
          child: Text(
            'Een schatting: iedereen verbruikt anders. Kijk na een paar weken '
            'wat je gewicht doet, en pas aan.',
            style: muted,
          ),
        ),
      ],
      [
        FilledButton(
          onPressed: _saving ? null : () => _finish(withTargets: true),
          child: const Text('Overnemen'),
        ),
        Reveal(
          child: coach
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: _saving ? null : _askCoach,
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Vraag de coach'),
                    ),
                  ],
                )
              : null,
        ),
        TextButton(
          onPressed: _saving ? null : () => _finish(withTargets: false),
          child: const Text('Zelf invullen'),
        ),
      ],
    );
  }
}
