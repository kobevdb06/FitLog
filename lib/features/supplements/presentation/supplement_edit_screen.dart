import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/schedule.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/util/notification_service.dart';
import '../../../core/widgets/day_picker.dart';
import '../../../core/widgets/ask_sheet.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/widgets/messages.dart';
import '../../../routing/routes.dart';
import '../domain/supplement.dart';
import 'supplement_amount.dart';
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
        title: const BarTitle('Supplement'),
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
            // Ideas for a name, until there is one.
            Reveal(
              child: _isNew && _name.text.trim().isEmpty
                  ? Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        child: Row(
                          spacing: AppSpacing.sm,
                          children: [
                            for (final name in kSupplementSuggestions)
                              ActionChip(
                                label: Text(name),
                                onPressed: () => setState(() {
                                  _name.text = name;
                                  _nameError = null;
                                }),
                              ),
                          ],
                        ),
                      ),
                    )
                  : null,
            ),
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
            AppCard(
              padding: EdgeInsets.zero,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MovingRows(
                      items: _moments,
                      idOf: (moment) => moment,
                      builder: (context, i, moment) => _momentRow(moment),
                    ),
                    LooseRow(
                      leading: Icon(
                        Icons.add,
                        color: AppColors.accentOf(context),
                      ),
                      title: 'Moment toevoegen',
                      titleStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: AppColors.accentOf(context)),
                      inset: kCardInset,
                      onTap: _addMoment,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            PickerField(
              label: 'Met of zonder eten',
              text: _withFood.label,
              onTap: _pickFood,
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
                'Nog een week over? Dan krijg je een melding.',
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

  Widget _momentRow(_MomentDraft moment) {
    final atHour = moment.kind == MomentKind.time;
    final amount = moment.amount ?? parseSupplementNumber(_dose.text);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: Divider.createBorderSide(context)),
      ),
      child: LooseRow(
        leading: Icon(
          atHour ? Icons.schedule : Icons.bolt_outlined,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        title: atHour ? clockLabel(moment.minute) : 'Na je workout',
        subtitle: !atHour
            ? 'Op trainingsdagen'
            : moment.weekdays.isEmpty
            ? 'Kies minstens één dag'
            : Formatters.capitalised(weekdaysLabel(moment.weekdays)),
        inset: kCardInset,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              amount == null ? '' : _unit.amount(amount),
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(width: AppSpacing.sm),
            const RowArrow(),
          ],
        ),
        onTap: () => _editMoment(moment),
      ),
    );
  }

  Future<void> _editMoment(_MomentDraft moment) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final atHour = moment.kind == MomentKind.time;
    final remove = await showAppSheet<bool>(
      context: context,
      title: atHour ? 'Moment' : 'Na je workout',
      large: true,
      note: Text(
        atHour ? 'Je krijgt dan een melding.' : 'Op de dagen dat je traint.',
      ),
      builder: (context) => _MomentForm(
        moment: moment,
        dose: parseSupplementNumber(_dose.text),
        unit: _unit,
        canRemove: _moments.length > 1,
      ),
    );
    if (!mounted) return;
    setState(() {
      if (remove ?? false) _moments = [..._moments]..remove(moment);
    });
  }

  Future<void> _pickFood() async {
    final picked = await showAppSheet<WithFood>(
      context: context,
      title: 'Met of zonder eten',
      large: true,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final food in WithFood.values)
            OptionRow(
              title: food.label,
              selected: food == _withFood,
              onTap: () => Navigator.of(context).pop(food),
            ),
        ],
      ),
    );
    if (picked != null) setState(() => _withFood = picked);
  }

  /// The same kind of sheet as every other choice in the app.
  Future<void> _pickUnit() async {
    final picked = await showAppSheet<SupplementUnit>(
      context: context,
      title: 'Eenheid',
      large: true,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final unit in SupplementUnit.values)
            OptionRow(
              title: unit.many,
              selected: unit == _unit,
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
      large: true,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          OptionRow(
            leading: const Icon(Icons.schedule),
            title: 'Op een vast uur',
            onTap: () => Navigator.of(context).pop(MomentKind.time),
          ),
          OptionRow(
            leading: const Icon(Icons.bolt_outlined),
            title: 'Na je workout',
            subtitle: 'Alleen op de dagen dat je traint',
            onTap: () => Navigator.of(context).pop(MomentKind.afterWorkout),
          ),
        ],
      ),
    );
    if (kind == null || !mounted) return;
    final last = _moments.lastOrNull;
    final moment = _MomentDraft(
      kind: kind,
      minute: last == null ? 8 * 60 : (last.minute + 12 * 60) % (24 * 60),
    );
    setState(() => _moments = [..._moments, moment]);
    // The hour is a guess, so it is asked straight away.
    if (kind == MomentKind.time) await _editMoment(moment);
  }

  Future<void> _pickLastDay() async {
    final today = trainingDay(DateTime.now());
    var none = false;
    final picked = await showDayPicker(
      context,
      title: 'Laatste dag',
      chosen: _lastDay == null ? null : dayOf(_lastDay!),
      opensAt: DateTime(today.year, today.month + 2, today.day),
      first: today,
      last: DateTime(today.year + 5, 12, 31),
      none: _lastDay == null ? null : ('Geen einddatum', () => none = true),
    );
    if (!mounted || (picked == null && !none)) return;
    setState(() => _lastDay = picked == null ? null : dayKey(picked));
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

/// One moment: its hour and its days, or "na je workout", and its amount.
/// Gives back true when it has to go; what you change is changed at once.
class _MomentForm extends StatefulWidget {
  const _MomentForm({
    required this.moment,
    required this.dose,
    required this.unit,
    required this.canRemove,
  });

  final _MomentDraft moment;
  final double? dose;
  final SupplementUnit unit;
  final bool canRemove;

  @override
  State<_MomentForm> createState() => _MomentFormState();
}

class _MomentFormState extends State<_MomentForm> {
  @override
  Widget build(BuildContext context) {
    final moment = widget.moment;
    final atHour = moment.kind == MomentKind.time;
    final amount = moment.amount ?? widget.dose;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              if (atHour)
                Expanded(
                  child: PickerField(
                    label: 'Uur',
                    text: clockLabel(moment.minute),
                    onTap: _pickTime,
                  ),
                ),
              Expanded(
                child: PickerField(
                  label: 'Hoeveel',
                  text: amount == null ? 'Kies' : widget.unit.amount(amount),
                  muted: amount == null,
                  onTap: _pickAmount,
                ),
              ),
            ],
          ),
          if (atHour) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Text(
                'Welke dagen?',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            WeekdayChips(
              isOn: moment.weekdays.has,
              onToggle: (day) =>
                  setState(() => moment.weekdays = moment.weekdays.toggle(day)),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          AskButton(
            'Klaar',
            // An hour without a day would never come.
            onPressed: atHour && moment.weekdays.isEmpty
                ? null
                : () => Navigator.of(context).pop(false),
          ),
          if (widget.canRemove)
            AskButton(
              'Moment verwijderen',
              weight: AskWeight.plainDanger,
              onPressed: () => Navigator.of(context).pop(true),
            ),
        ],
      ),
    );
  }

  Future<void> _pickTime() async {
    final moment = widget.moment;
    final picked = await showDayTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: moment.minute ~/ 60,
        minute: moment.minute % 60,
      ),
      helpText: 'Om hoe laat?',
    );
    if (picked == null || !mounted) return;
    setState(() => moment.minute = picked.hour * 60 + picked.minute);
  }

  Future<void> _pickAmount() async {
    final value = await askSupplementAmount(
      context,
      title: 'Hoeveel op dit moment?',
      unit: widget.unit,
      current: widget.moment.amount ?? widget.dose,
    );
    if (value == null || !mounted) return;
    setState(() => widget.moment.amount = value == widget.dose ? null : value);
  }
}
