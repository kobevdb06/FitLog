import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/cardio.dart';
import '../../../core/db/dao/cardio_dao.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/step_page.dart';
import 'cardio_icons.dart';
import 'cardio_providers.dart';
import 'cardio_values_form.dart';

/// A machine on the first page: one that is there, one the app knows, or one
/// you just named.
class _Choice {
  _Choice({required this.kind, required this.name, this.id, this.on = false})
    : wasOn = on;

  final CardioMachineKind kind;
  final String name;
  final String? id;

  /// It was in the list already: its values need no page of their own.
  final bool wasOn;
  bool on;

  late List<CardioValueDraft> values = [
    for (final preset in kind.presets) CardioValueDraft.preset(preset),
  ];
}

/// Which machines your gym has, and for each new one what is on its screen:
/// a page per machine. The first time, and again from the pencil.
class CardioSetupScreen extends ConsumerStatefulWidget {
  const CardioSetupScreen({super.key});

  @override
  ConsumerState<CardioSetupScreen> createState() => _CardioSetupScreenState();
}

class _CardioSetupScreenState extends ConsumerState<CardioSetupScreen> {
  List<_Choice>? _choices;

  /// 0 picks the machines, then one page for each new one.
  int _step = 0;
  bool _saving = false;

  List<_Choice> get _new => [
    for (final c in _choices ?? const <_Choice>[])
      if (c.on && !c.wasOn) c,
  ];

  /// Set up before: this is changing it.
  bool get _again => _choices?.any((c) => c.wasOn) ?? false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await ref
        .read(databaseProvider)
        .cardioDao
        .machines(removed: true);
    _Choice of(CardioMachine m) =>
        _Choice(kind: m.kind, name: m.name, id: m.id, on: !m.row.isRemoved)
          ..values = [for (final v in m.values) CardioValueDraft.of(v)];
    if (!mounted) return;
    setState(() {
      _choices = [
        for (final kind in CardioMachineKind.values)
          if (kind != CardioMachineKind.own)
            switch (all.where((m) => m.kind == kind).firstOrNull) {
              final m? => of(m),
              null => _Choice(kind: kind, name: kind.label),
            },
        for (final m in all)
          if (m.kind == CardioMachineKind.own) of(m),
      ];
    });
  }

  Future<void> _addOwn() async {
    final name = await promptForText(
      context,
      title: 'Eigen toestel',
      hintText: 'Hoe heet het?',
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    setState(
      () => _choices!.add(
        _Choice(kind: CardioMachineKind.own, name: name.trim())..on = true,
      ),
    );
  }

  Future<void> _next() async {
    if (_step < _new.length) {
      setState(() => _step++);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    final dao = ref.read(databaseProvider).cardioDao;
    for (final choice in _choices!) {
      if (choice.on && !choice.wasOn) {
        await dao.saveMachine(
          id: choice.id,
          kind: choice.kind,
          name: choice.name,
          values: choice.values,
        );
      } else if (!choice.on && choice.wasOn) {
        await dao.removeMachine(choice.id!);
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final choices = _choices;
    final machine = _step == 0 ? null : _new[_step - 1];
    final steps = _new.length + 1;
    final picked = choices?.where((c) => c.on).length ?? 0;

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step--);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(machine?.name ?? 'Jouw toestellen')),
        body: choices == null
            ? const PageLoading()
            : ListView(
                key: ValueKey(_step),
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                children: [
                  if (steps > 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        kPageInset,
                        AppSpacing.sm,
                        kPageInset,
                        0,
                      ),
                      child: StepBars(step: _step + 1, of: steps),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      kPageInset,
                      AppSpacing.md,
                      kPageInset,
                      AppSpacing.sm,
                    ),
                    child: Text(
                      machine != null
                          ? cardioValuesHint(machine.kind, machine.name)
                          : _again
                          ? 'Zet je een toestel uit, dan blijven je sessies '
                                'bewaard.'
                          : 'Tik alles aan wat je gebruikt. Je kan dit later '
                                'nog aanpassen.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (machine != null)
                    CardioValuesForm(
                      values: machine.values,
                      onChanged: () => setState(() {}),
                    )
                  else
                    CardioTiles(
                      children: [
                        for (final choice in choices)
                          _PickTile(
                            kind: choice.kind,
                            name: choice.name,
                            on: choice.on,
                            onTap: () => setState(() => choice.on = !choice.on),
                          ),
                        _PickTile(
                          kind: CardioMachineKind.own,
                          name: CardioMachineKind.own.label,
                          adding: true,
                          on: false,
                          onTap: _addOwn,
                        ),
                      ],
                    ),
                ],
              ),
        bottomNavigationBar: BottomButtons(
          children: [
            FilledButton(
              onPressed: _saving || (picked == 0 && !_again) ? null : _next,
              child: Text(
                _step < _new.length
                    ? _step == 0
                          ? 'Verder met ${Formatters.amount(picked, 'toestel', 'toestellen')}'
                          : 'Volgende: ${_new[_step].name}'
                    : 'Opslaan',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What to do on the page of one machine.
String cardioValuesHint(CardioMachineKind kind, String name) =>
    'Zet aan wat ${kind == CardioMachineKind.own ? name : 'jouw ${name.toLowerCase()}'} '
    'toont. De tijd houdt FitLog zelf bij.';

/// Tiles two by two, the ones beside each other equally high: large letters
/// make them higher, not cut off.
class CardioTiles extends StatelessWidget {
  const CardioTiles({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: Column(
      children: [
        for (var i = 0; i < children.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: children[i]),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: i + 1 < children.length
                        ? children[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class _PickTile extends StatelessWidget {
  const _PickTile({
    required this.kind,
    required this.name,
    required this.on,
    required this.onTap,
    this.adding = false,
  });

  final CardioMachineKind kind;
  final String name;
  final bool on;
  final bool adding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colours = theme.colorScheme;
    return Semantics(
      button: true,
      selected: adding ? null : on,
      child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: Container(
          constraints: const BoxConstraints(minHeight: 112),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(
              width: 2,
              color: on ? colours.onSurface : Colors.transparent,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  MachineIcon(kind, adding: adding),
                  if (on)
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: colours.onSurface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check,
                        size: 16,
                        color: colours.surface,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                name,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One machine: what it shows, its name when it is your own, and taking it
/// out of the list.
class CardioMachineEditScreen extends ConsumerStatefulWidget {
  const CardioMachineEditScreen({super.key, required this.machineId});

  final String machineId;

  @override
  ConsumerState<CardioMachineEditScreen> createState() =>
      _CardioMachineEditScreenState();
}

class _CardioMachineEditScreenState
    extends ConsumerState<CardioMachineEditScreen> {
  List<CardioValueDraft>? _values;
  String? _name;

  Future<void> _rename() async {
    final name = await promptForText(
      context,
      title: 'Naam',
      initialValue: _name,
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    setState(() => _name = name.trim());
  }

  Future<void> _remove() async {
    final sure = await confirm(
      context,
      title: '$_name uit je lijst halen?',
      message:
          'Je sessies blijven bewaard. Zet je het toestel later weer aan, '
          'dan staan ze er terug bij.',
      confirmLabel: 'Uit de lijst',
    );
    if (!sure || !mounted) return;
    await ref.read(databaseProvider).cardioDao.removeMachine(widget.machineId);
    // Past the page of the machine it was opened from.
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _save(CardioMachine machine) async {
    await ref
        .read(databaseProvider)
        .cardioDao
        .saveMachine(
          id: machine.id,
          kind: machine.kind,
          name: _name!,
          values: _values!,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final machine = ref.watch(cardioMachineProvider(widget.machineId)).value;
    if (machine == null) {
      return Scaffold(appBar: AppBar(), body: const PageLoading());
    }
    final values = _values ??= [
      for (final v in machine.values) CardioValueDraft.of(v),
    ];
    final name = _name ??= machine.name;
    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [
          PopupMenuButton<bool>(
            popUpAnimationStyle: AppMotion.popup,
            tooltip: 'Meer',
            onSelected: (rename) => rename ? _rename() : _remove(),
            itemBuilder: (context) => [
              menuItem(
                value: true,
                icon: Icons.edit_outlined,
                label: 'Naam aanpassen',
              ),
              menuItem(
                value: false,
                icon: Icons.delete_outline,
                label: 'Uit je lijst halen',
                destructive: true,
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kPageInset),
            child: Text(
              '${cardioValuesHint(machine.kind, name)} Zet je iets uit, dan '
              'houden je oude sessies hun cijfers.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          CardioValuesForm(values: values, onChanged: () => setState(() {})),
        ],
      ),
      bottomNavigationBar: BottomButtons(
        children: [
          FilledButton(
            onPressed: () => _save(machine),
            child: const Text('Opslaan'),
          ),
        ],
      ),
    );
  }
}
