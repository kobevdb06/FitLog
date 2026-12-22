import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/nutrition_targets.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../routing/routes.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../chat/presentation/coach_session.dart';
import '../data/intake.dart';
import '../domain/nutrition_format.dart';
import 'entry_sheet.dart' show NumberField;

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
    showSnack(
      context,
      withTargets ? 'Je doelen staan klaar.' : 'Bewaard, zonder doel.',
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
      showSnack(context, blocked, isError: true);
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
      showSnack(
        context,
        'De coach ziet je voeding pas als je gezondheidsgegevens deelt.',
        isError: true,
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
        title: const Text('Voeding instellen'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _skip,
            child: const Text('Overslaan'),
          ),
        ],
      ),
      body: a == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // A track that differs from the fill: in the light theme
                // both were blue, and the bar looked full from the start.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(
                        value: (_page + 1) / _count,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3),
                        color: Theme.of(context).colorScheme.primary,
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Stap ${_page + 1} van $_count',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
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
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      // Under each other when they do not fit side by side.
                      child: OverflowBar(
                        alignment: _page > 0
                            ? MainAxisAlignment.spaceBetween
                            : MainAxisAlignment.end,
                        overflowAlignment: OverflowBarAlignment.end,
                        overflowDirection: VerticalDirection.up,
                        children: [
                          if (_page > 0)
                            TextButton(
                              onPressed: () => _pages.previousPage(
                                duration: AppMotion.of(context, AppMotion.move),
                                curve: AppMotion.moveCurve,
                              ),
                              child: const Text('Terug'),
                            ),
                          FilledButton(
                            onPressed: _pageValid ? _next : null,
                            child: Text(_page == 0 ? 'Beginnen' : 'Volgende'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _scroll(List<Widget> children) => ListView(
    padding: const EdgeInsets.all(AppSpacing.lg),
    children: children,
  );

  Widget _title(BuildContext context, String text, [String? sub]) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: theme.textTheme.titleLarge),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                sub,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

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
      Text('Geslacht', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: AppSpacing.xs),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          for (final s in Sex.values)
            ChoiceChip(
              label: Text(s.label),
              selected: a.sex == s,
              onSelected: (_) => setState(() => a.sex = s),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Geboortedatum'),
        subtitle: Text(
          a.birthDate == null
              ? 'Tik om in te vullen'
              : '${a.birthDate!.day}/${a.birthDate!.month}/${a.birthDate!.year}'
                    ' · ${a.ageAt(now)} jaar',
        ),
        trailing: const Icon(Icons.edit_calendar_outlined),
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
      NumberField(
        controller: _height,
        label: 'Lengte',
        suffix: f.lengthUnitLabel,
        onChanged: (_) => setState(() {}),
      ),
      NumberField(
        controller: _weight,
        label: 'Gewicht',
        suffix: f.weightUnitLabel,
        onChanged: (_) => setState(() {}),
      ),
    ]);
  }

  Widget _yesNo(String question, bool? value, ValueChanged<bool> onChanged) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(question),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                ChoiceChip(
                  label: const Text('Nee'),
                  selected: value == false,
                  onSelected: (_) => onChanged(false),
                ),
                ChoiceChip(
                  label: const Text('Ja'),
                  selected: value == true,
                  onSelected: (_) => onChanged(true),
                ),
              ],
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

  Widget _option<T>({
    required T value,
    required T group,
    required String title,
    String? subtitle,
    required ValueChanged<T> onTap,
    bool enabled = true,
  }) {
    final selected = value == group;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: ListTile(
        enabled: enabled,
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: selected ? const Icon(Icons.check_circle) : null,
        onTap: enabled ? () => onTap(value) : null,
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
      for (final band in TrainingBand.values)
        _option(
          value: band,
          group: a.training,
          title: band.label,
          subtitle: band == suggested ? 'Volgens je logboek' : null,
          onTap: (v) => setState(() => a.training = v),
        ),
      const SizedBox(height: AppSpacing.md),
      Text('En buiten de gym?', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppSpacing.sm),
      for (final act in DailyActivity.values)
        _option(
          value: act,
          group: a.activity,
          title: act.label,
          subtitle: act.description,
          onTap: (v) => setState(() => a.activity = v),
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
      for (final goal in NutritionGoal.values)
        _option(
          value: goal,
          group: a.goal,
          title: goal.label,
          subtitle: goal == NutritionGoal.lose && !canLose
              ? 'Niet met een BMI onder 18,5'
              : null,
          enabled: goal != NutritionGoal.lose || canLose,
          onTap: (v) => setState(() => a.goal = v),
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
      return _scroll([
        _title(context, 'Geen doel'),
        Text(why, style: theme.textTheme.bodyMedium),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: _saving ? null : () => _finish(withTargets: false),
          child: const Text('Naar je logboek'),
        ),
      ]);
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
    return _scroll([
      _title(context, 'Je doelen per dag'),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(kcalLabel(t.kcal), style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Text('Eiwit ${gramsNumber(t.protein)} g'),
            Text('Koolhydraten ${gramsNumber(t.carbs)} g'),
            Text('Vet ${gramsNumber(t.fat)} g'),
          ],
        ),
      ),
      if (t.goal != a.goal)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Text(
            'Afvallen is met deze cijfers niet zinvol: dit is wat je '
            'verbruikt.',
            style: theme.textTheme.bodyMedium,
          ),
        ),
      if (t.floored)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Text(
            'Dat is laag: houd het niet langer dan een paar weken vol zonder '
            'begeleiding.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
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
      Text(
        'Een schatting: iedereen verbruikt anders. Kijk na een paar weken '
        'wat je gewicht doet, en pas aan.',
        style: muted,
      ),
      const SizedBox(height: AppSpacing.lg),
      FilledButton(
        onPressed: _saving ? null : () => _finish(withTargets: true),
        child: const Text('Overnemen'),
      ),
      if (coach)
        OutlinedButton.icon(
          onPressed: _saving ? null : _askCoach,
          icon: const Icon(Icons.chat_bubble_outline),
          label: const Text('Vraag de coach'),
        ),
      TextButton(
        onPressed: _saving ? null : () => _finish(withTargets: false),
        child: const Text('Zelf invullen'),
      ),
    ]);
  }
}
