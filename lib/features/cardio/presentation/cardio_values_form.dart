import 'package:flutter/material.dart';

import '../../../core/db/dao/cardio_dao.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import 'cardio_icons.dart';

/// What a machine shows, in two groups with a switch each: what you change on
/// the way, and what you read off at the end. The [values] are changed where
/// they stand; [onChanged] says that they were.
class CardioValuesForm extends StatelessWidget {
  const CardioValuesForm({
    super.key,
    required this.values,
    required this.onChanged,
  });

  final List<CardioValueDraft> values;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget group(String title, bool during) {
      final rows = [
        for (final value in values)
          if (value.isDuring == during)
            _ValueRow(
              value: value,
              onSwitched: (on) {
                value.isOn = on;
                onChanged();
              },
              onTap: () => _edit(context, value),
            ),
      ];
      if (rows.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(container: true, header: true, child: SectionHeader(title)),
          SettingsCard(children: rows),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        group('Verander je onderweg', true),
        group('Lees je af op het einde', false),
        Semantics(
          container: true,
          button: true,
          child: InkWell(
            onTap: () => _edit(context, null),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kPageInset,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Icon(Icons.add, color: theme.colorScheme.primary),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        'Eigen waarde',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, CardioValueDraft? value) async {
    final result = await showAppSheet<_ValueResult>(
      context: context,
      title: value == null ? 'Eigen waarde' : value.name,
      large: true,
      builder: (context) => _ValueSheet(
        value: value,
        taken: {
          for (final v in values)
            if (v != value) v.name.toLowerCase(),
        },
      ),
    );
    if (result == null) return;
    if (result.draft case final draft?) {
      if (value == null) {
        values.add(draft);
      } else {
        value
          ..name = draft.name
          ..unit = draft.unit
          ..icon = draft.icon
          ..isDuring = draft.isDuring;
      }
    } else {
      values.remove(value);
    }
    onChanged();
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.value,
    required this.onSwitched,
    required this.onTap,
  });

  final CardioValueDraft value;
  final ValueChanged<bool> onSwitched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.only(
            left: kCardInset,
            right: AppSpacing.sm,
          ),
          child: Row(
            children: [
              CardioIcon(value.icon, size: 22),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: value.name,
                    children: [
                      if (value.unit.isNotEmpty)
                        TextSpan(
                          text: ', ${value.unit}',
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              Semantics(
                label: value.name,
                child: Switch(value: value.isOn, onChanged: onSwitched),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The value as it was filled in, or null when it goes.
typedef _ValueResult = ({CardioValueDraft? draft});

/// Name, unit, icon, and when you fill it in.
class _ValueSheet extends StatefulWidget {
  const _ValueSheet({required this.value, required this.taken});

  final CardioValueDraft? value;

  /// The names that are there, in small letters.
  final Set<String> taken;

  @override
  State<_ValueSheet> createState() => _ValueSheetState();
}

class _ValueSheetState extends State<_ValueSheet> {
  late final _name = TextEditingController(text: widget.value?.name);
  late final _unit = TextEditingController(text: widget.value?.unit);
  late String _icon = widget.value?.icon ?? CardioIcons.slider.wire;
  late bool _during = widget.value?.isDuring ?? true;
  String? _error;

  /// What sessions already hold keeps its moment; and what the app reckons
  /// with keeps its unit.
  bool get _stored => widget.value?.id != null;
  bool get _known => widget.value?.role != null;

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _error = 'Geef een naam');
    if (widget.taken.contains(name.toLowerCase())) {
      return setState(() => _error = 'Deze naam is er al');
    }
    Navigator.of(context).pop((
      draft: CardioValueDraft(
        name: name,
        unit: _unit.text.trim(),
        icon: _icon,
        isDuring: _during,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            maxLength: 30,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Naam',
              errorText: _error,
              counterText: '',
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          if (!_known) ...[
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _unit,
              maxLength: 10,
              decoration: const InputDecoration(
                labelText: 'Eenheid, mag leeg blijven',
                counterText: '',
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Material(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () async {
                final name = _name.text.trim();
                final picked = await _pickIcon(
                  context,
                  title: name.isEmpty ? 'Icoon kiezen' : 'Icoon voor $name',
                  current: _icon,
                );
                if (picked != null && mounted) setState(() => _icon = picked);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Icoon', style: muted),
                          Text(
                            CardioIcons.fromWire(_icon).label,
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                    CardioIcon(_icon, size: 26),
                    const SizedBox(width: AppSpacing.md),
                    const RowArrow(),
                  ],
                ),
              ),
            ),
          ),
          if (!_stored && !_known) ...[
            const SizedBox(height: AppSpacing.md),
            _When(
              title: 'Verander je onderweg',
              hint: 'Zoals helling of weerstand',
              selected: _during,
              onTap: () => setState(() => _during = true),
            ),
            _When(
              title: 'Lees je af op het einde',
              hint: 'Zoals calorieën of afstand',
              selected: !_during,
              onTap: () => setState(() => _during = false),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _save,
            child: Text(widget.value == null ? 'Toevoegen' : 'Opslaan'),
          ),
          if (widget.value != null && !_stored && !_known) ...[
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop((draft: null)),
              child: const Text('Verwijderen'),
            ),
          ],
        ],
      ),
    );
  }
}

class _When extends StatelessWidget {
  const _When({
    required this.title,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    inMutuallyExclusiveGroup: true,
    checked: selected,
    child: Material(
      color: selected
          ? Theme.of(context).colorScheme.surfaceContainerHighest
          : Colors.transparent,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: LooseRow(
        inset: AppSpacing.lg,
        title: title,
        subtitle: hint,
        trailing: selected ? const Icon(Icons.check) : null,
        onTap: onTap,
      ),
    ),
  );
}

/// Twenty icons, and Klaar: null when the sheet is put away.
Future<String?> _pickIcon(
  BuildContext context, {
  required String title,
  required String current,
}) {
  var chosen = current;
  return showAppSheet<String>(
    context: context,
    title: title,
    large: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final colours = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GridView.count(
                crossAxisCount: 5,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                children: [
                  for (final icon in CardioIcons.values)
                    Semantics(
                      button: true,
                      selected: icon.wire == chosen,
                      label: icon.label,
                      child: Material(
                        color: icon.wire == chosen
                            ? colours.onSurface
                            : colours.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => setState(() => chosen = icon.wire),
                          child: Center(
                            child: CardioIcon(
                              icon.wire,
                              size: 26,
                              color: icon.wire == chosen
                                  ? colours.surface
                                  : colours.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(chosen),
                child: const Text('Klaar'),
              ),
            ],
          ),
        );
      },
    ),
  );
}
