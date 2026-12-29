import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/util/notification_service.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/messages.dart';
import '../../../routing/routes.dart';
import '../domain/supplement.dart';
import 'supplement_providers.dart';
import '../../../core/widgets/appear.dart';

/// Adding a supplement, or changing one: its name and dose, when you take
/// it, and optionally your stock and when it ends (DECISIONS 314).
class SupplementEditScreen extends ConsumerStatefulWidget {
  const SupplementEditScreen({super.key, this.supplementId, this.draft});

  /// Null for a new one.
  final String? supplementId;

  /// What a new one starts as: the coach's proposal, from Aanpassen. Saved,
  /// the screen hands back the new id instead of opening its page.
  final SupplementDraft? draft;

  @override
  ConsumerState<SupplementEditScreen> createState() =>
      _SupplementEditScreenState();
}

class _MomentDraft {
  _MomentDraft({
    this.id,
    required this.kind,
    this.minute = 8 * 60,
    this.amount,
    this.weekdays = const WeekdaySet(0x7F),
  });

  final String? id;
  final MomentKind kind;
  int minute;

  /// Its own amount, or null for the dose at the top.
  double? amount;
  WeekdaySet weekdays;
}

class _SupplementEditScreenState extends ConsumerState<SupplementEditScreen> {
  final _name = TextEditingController();
  final _dose = TextEditingController();
  final _stock = TextEditingController();
  final _note = TextEditingController();
  SupplementUnit _unit = SupplementUnit.g;
  WithFood _withFood = WithFood.any;
  int? _lastDay;
  List<_MomentDraft> _moments = [_MomentDraft(kind: MomentKind.time)];
  bool _filled = false;

  /// What is wrong with a field, said at the field itself.
  String? _nameError;
  String? _doseError;
  String? _stockError;
  final _nameFocus = FocusNode();
  final _doseFocus = FocusNode();
  final _stockFocus = FocusNode();

  bool get _isNew => widget.supplementId == null;

  @override
  void initState() {
    super.initState();
    if (widget.draft case final draft?) _fillDraft(draft);
  }

  void _fillDraft(SupplementDraft draft) {
    _name.text = draft.name;
    _unit = draft.unit;
    _withFood = draft.withFood;
    _lastDay = draft.lastDay;
    _note.text = draft.note ?? '';
    if (draft.stock case final stock?) {
      _stock.text = formatSupplementNumber(stock);
    }
    final amounts = {for (final m in draft.moments) m.amount};
    final dose = amounts.length == 1
        ? amounts.single
        : draft.moments.firstOrNull?.amount;
    if (dose != null) _dose.text = formatSupplementNumber(dose);
    if (draft.moments.isNotEmpty) {
      _moments = [
        for (final m in draft.moments)
          _MomentDraft(
            kind: MomentKind.fromWire(m.kind),
            minute: m.minuteOfDay ?? 8 * 60,
            amount: m.amount == dose ? null : m.amount,
            weekdays: WeekdaySet(m.weekdays),
          ),
      ];
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _dose.dispose();
    _stock.dispose();
    _note.dispose();
    _nameFocus.dispose();
    _doseFocus.dispose();
    _stockFocus.dispose();
    super.dispose();
  }

  void _fill(Supplement supplement) {
    _filled = true;
    final row = supplement.row;
    _name.text = row.name;
    _unit = supplement.unit;
    _withFood = supplement.withFood;
    _lastDay = row.lastDay;
    _note.text = row.note ?? '';
    if (row.stock case final stock?) {
      _stock.text = formatSupplementNumber(stock);
    }
    final amounts = {for (final m in supplement.moments) m.amount};
    final dose = amounts.length == 1
        ? amounts.single
        : supplement.moments.isEmpty
        ? null
        : supplement.moments.first.amount;
    if (dose != null) _dose.text = formatSupplementNumber(dose);
    _moments = [
      for (final m in supplement.moments)
        _MomentDraft(
          id: m.id,
          kind: MomentKind.fromWire(m.kind),
          minute: m.minuteOfDay ?? 8 * 60,
          amount: m.amount == dose ? null : m.amount,
          weekdays: WeekdaySet(m.weekdays),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!_isNew && !_filled) {
      final existing = ref
          .watch(supplementProvider(widget.supplementId!))
          .value;
      if (existing != null) _fill(existing);
    }

    return Scaffold(
      appBar: AppBar(
        title: BarTitle(_isNew ? 'Nieuw supplement' : 'Bewerken'),
        titleSpacing: 0,
        actions: [
          if (!_isNew)
            PopupMenuButton<VoidCallback>(
              popUpAnimationStyle: AppMotion.popup,
              tooltip: 'Meer',
              onSelected: (action) => action(),
              itemBuilder: (context) => [
                menuItem(
                  value: _delete,
                  icon: Icons.delete_outline,
                  label: 'Verwijderen',
                  destructive: true,
                ),
              ],
            ),
          ListenableBuilder(
            listenable: Listenable.merge([_name, _dose]),
            builder: (context, _) => SaveButton(
              ready:
                  _name.text.trim().isNotEmpty &&
                  (_dose.text.trim().isNotEmpty ||
                      _moments.every((m) => m.amount != null)),
              onPressed: _save,
            ),
          ),
        ],
      ),
      // All of it laid out, so a field with a mistake can come into sight.
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _name,
              focusNode: _nameFocus,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Naam',
                error: _nameError == null ? null : FieldError(_nameError!),
              ),
              onChanged: (_) => setState(() => _nameError = null),
            ),
            if (_isNew) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final name in kSupplementSuggestions)
                    if (name != _name.text.trim())
                      ActionChip(
                        label: Text(name),
                        onPressed: () => setState(() => _name.text = name),
                      ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _dose,
                    focusNode: _doseFocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Dosis',
                      error: _doseError == null
                          ? null
                          : FieldError(_doseError!),
                    ),
                    onChanged: (_) => setState(() => _doseError = null),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: PickerField(
                    label: 'Eenheid',
                    text: _unit.many,
                    onTap: _pickUnit,
                  ),
                ),
              ],
            ),
            const SectionHeader(
              'Wanneer',
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.sm,
              ),
            ),
            MovingRows(
              items: _moments,
              idOf: (moment) => moment,
              builder: (context, i, moment) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _MomentCard(
                  moment: moment,
                  dose: parseSupplementNumber(_dose.text),
                  unit: _unit,
                  onChanged: () => setState(() {}),
                  onRemove: _moments.length == 1
                      ? null
                      : () => setState(() => _moments.removeAt(i)),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _addMoment,
                icon: const Icon(Icons.add),
                label: const Text('Moment toevoegen'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final food in WithFood.values)
                  ChoiceChip(
                    label: Text(food.label),
                    selected: _withFood == food,
                    onSelected: (_) => setState(() => _withFood = food),
                  ),
              ],
            ),
            const SectionHeader(
              'Voorraad',
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.sm,
              ),
            ),
            NumberCard(
              children: [
                NumberRow(
                  controller: _stock,
                  focusNode: _stockFocus,
                  label: 'Nog in huis',
                  suffix: _unit.many,
                  optional: true,
                  error: _stockError,
                  onChanged: (_) {
                    if (_stockError != null) setState(() => _stockError = null);
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Loose(
              child: Text(
                'Gaat omlaag met elke dosis. Nog een week over? Dan krijg je '
                'een melding.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SectionHeader(
              'Tot wanneer',
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.sm,
              ),
            ),
            PickerField(
              label: 'Laatste dag',
              text: _lastDay == null
                  ? 'Geen einddatum'
                  : _dateLabel(dayOf(_lastDay!)),
              muted: _lastDay == null,
              onTap: _pickLastDay,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _note,
              maxLines: 3,
              minLines: 1,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Notitie, mag leeg',
                hintText: 'bijvoorbeeld merk, 1 schep = 5 g',
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
      ),
    );
  }

  /// The same kind of sheet as every other choice in the app.
  Future<void> _pickUnit() async {
    final picked = await showAppSheet<SupplementUnit>(
      context: context,
      title: 'Eenheid',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final unit in SupplementUnit.values)
            ListTile(
              title: Text(unit.many),
              trailing: unit == _unit ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop(unit),
            ),
        ],
      ),
    );
    if (picked != null) setState(() => _unit = picked);
  }

  Future<void> _addMoment() async {
    final kind = await showAppSheet<MomentKind>(
      context: context,
      title: 'Wanneer neem je het?',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.schedule),
            title: const Text('Op een vast uur'),
            onTap: () => Navigator.of(context).pop(MomentKind.time),
          ),
          ListTile(
            leading: const Icon(Icons.fitness_center),
            title: const Text('Na je workout'),
            subtitle: const Text('Alleen op de dagen dat je traint'),
            onTap: () => Navigator.of(context).pop(MomentKind.afterWorkout),
          ),
        ],
      ),
    );
    if (kind == null) return;
    setState(() {
      final last = _moments.lastOrNull;
      _moments.add(
        _MomentDraft(
          kind: kind,
          minute: last == null ? 8 * 60 : (last.minute + 12 * 60) % (24 * 60),
        ),
      );
    });
  }

  Future<void> _pickLastDay() async {
    final today = trainingDay(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastDay == null
          ? DateTime(today.year, today.month + 2, today.day)
          : dayOf(_lastDay!),
      firstDate: today,
      lastDate: DateTime(today.year + 5),
      helpText: 'Laatste dag',
    );
    if (picked == null) {
      if (_lastDay != null && mounted) {
        final clear = await confirm(
          context,
          title: 'Geen einddatum?',
          message: 'Dan neem je het tot je het zelf stopt.',
          confirmLabel: 'Geen einddatum',
        );
        if (clear) setState(() => _lastDay = null);
      }
      return;
    }
    setState(() => _lastDay = dayKey(picked));
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final dose = parseSupplementNumber(_dose.text);
    final stockText = _stock.text.trim();
    final stock = stockText.isEmpty ? null : parseSupplementNumber(stockText);
    setState(() {
      _nameError = name.isEmpty ? 'Geef het een naam' : null;
      _doseError = dose == null && _moments.any((m) => m.amount == null)
          ? 'Een getal boven nul'
          : null;
      _stockError = stockText.isNotEmpty && stock == null
          ? 'Een getal boven nul, of leeg'
          : null;
    });
    final wrong = _nameError != null
        ? _nameFocus
        : _doseError != null
        ? _doseFocus
        : _stockError != null
        ? _stockFocus
        : null;
    if (wrong != null) {
      // Below it in a long form the field is out of sight; the keyboard
      // brings it up.
      wrong.requestFocus();
      return;
    }
    // About more than one field, so in a message, wherever you are.
    if (_moments.isEmpty) {
      showMessage(context, MessageKind.info, 'Kies wanneer je het neemt');
      return;
    }
    if (_moments.any((m) => m.kind == MomentKind.time && m.weekdays.isEmpty)) {
      showMessage(
        context,
        MessageKind.info,
        'Kies voor elk uur minstens één dag',
      );
      return;
    }
    // An hour is a reminder, and Android shows none without asking first.
    if (_moments.any((m) => m.kind == MomentKind.time) &&
        (ref.read(settingsProvider).value?.supplementReminders ?? false)) {
      unawaited(NotificationService.instance.ensurePermission());
    }
    final note = _note.text.trim();
    final id = await ref
        .read(supplementActionsProvider)
        .save(
          id: widget.supplementId,
          name: name,
          unit: _unit,
          withFood: _withFood,
          stock: stock,
          lastDay: _lastDay,
          note: note.isEmpty ? null : note,
          moments: [
            for (final m in _moments)
              SupplementMomentDraft(
                id: m.id,
                kind: m.kind.wire,
                minuteOfDay: m.kind == MomentKind.time ? m.minute : null,
                amount: m.amount ?? dose!,
                weekdays: m.weekdays.mask,
              ),
          ],
        );
    if (!mounted) return;
    if (widget.draft != null) {
      context.pop(id);
    } else if (_isNew) {
      context.pushReplacement(Routes.supplementDetail(id));
    } else {
      context.pop();
    }
  }

  Future<void> _delete() async {
    final sure = await confirm(
      context,
      title: '${_name.text.trim()} verwijderen?',
      message:
          'Het verdwijnt met alles wat je ervoor afvinkte. Wil je het '
          'alleen even niet nemen, pauzeer het dan.',
      confirmLabel: 'Verwijderen',
      destructive: true,
    );
    if (!sure || !mounted) return;
    await ref.read(supplementActionsProvider).delete(widget.supplementId!);
    if (mounted) context.go(Routes.supplements);
  }

  static String _dateLabel(DateTime day) {
    const months = [
      'januari',
      'februari',
      'maart',
      'april',
      'mei',
      'juni',
      'juli',
      'augustus',
      'september',
      'oktober',
      'november',
      'december',
    ];
    return '${day.day} ${months[day.month - 1]} ${day.year}';
  }
}

/// One moment: its hour or "na je workout", its amount, and its days.
class _MomentCard extends StatelessWidget {
  const _MomentCard({
    required this.moment,
    required this.dose,
    required this.unit,
    required this.onChanged,
    required this.onRemove,
  });

  final _MomentDraft moment;
  final double? dose;
  final SupplementUnit unit;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final amount = moment.amount ?? dose;
    const letters = ['M', 'D', 'W', 'D', 'V', 'Z', 'Z'];
    const names = [
      'maandag',
      'dinsdag',
      'woensdag',
      'donderdag',
      'vrijdag',
      'zaterdag',
      'zondag',
    ];
    final atHour = moment.kind == MomentKind.time;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                atHour ? Icons.schedule : Icons.fitness_center,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: atHour
                    ? TextButton(
                        style: TextButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => _pickTime(context),
                        child: Text(
                          clockLabel(moment.minute),
                          style: theme.textTheme.titleMedium,
                        ),
                      )
                    : Text('Na je workout', style: theme.textTheme.titleMedium),
              ),
              TextButton(
                onPressed: () => _pickAmount(context),
                child: Text(amount == null ? 'Hoeveel?' : unit.amount(amount)),
              ),
              if (onRemove != null)
                IconButton(
                  tooltip: 'Moment weghalen',
                  icon: const Icon(Icons.close),
                  onPressed: onRemove,
                ),
            ],
          ),
          Reveal(
            child: atHour
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (
                        var day = DateTime.monday;
                        day <= DateTime.sunday;
                        day++
                      )
                        Flexible(
                          child: Semantics(
                            label: names[day - 1],
                            selected: moment.weekdays.has(day),
                            button: true,
                            child: ExcludeSemantics(
                              child: ChoiceChip(
                                label: Text(letters[day - 1]),
                                showCheckmark: false,
                                visualDensity: VisualDensity.compact,
                                selected: moment.weekdays.has(day),
                                onSelected: (_) {
                                  moment.weekdays = moment.weekdays.toggle(day);
                                  onChanged();
                                },
                              ),
                            ),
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

  Future<void> _pickTime(BuildContext context) async {
    final picked = await showDayTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: moment.minute ~/ 60,
        minute: moment.minute % 60,
      ),
      helpText: 'Om hoe laat?',
    );
    if (picked == null) return;
    moment.minute = picked.hour * 60 + picked.minute;
    onChanged();
  }

  Future<void> _pickAmount(BuildContext context) async {
    final text = await promptForText(
      context,
      title: 'Hoeveel op dit moment? (${unit.many})',
      initialValue: moment.amount == null && dose == null
          ? null
          : formatSupplementNumber(moment.amount ?? dose!),
      confirmLabel: 'Klaar',
    );
    if (text == null) return;
    final value = parseSupplementNumber(text);
    if (value == null) return;
    moment.amount = value == dose ? null : value;
    onChanged();
  }
}
