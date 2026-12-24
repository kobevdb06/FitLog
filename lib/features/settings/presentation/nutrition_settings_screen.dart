import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/messages.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../../routing/routes.dart';
import '../../../core/util/notification_service.dart';
import '../../health/presentation/nutrition_health_providers.dart';
import '../../nutrition/domain/nutrition_format.dart';
import '../../nutrition/presentation/day_plan_providers.dart';
import '../../nutrition/presentation/photo_estimate_screen.dart'
    show confirmPhoto;
import '../../../core/widgets/appear.dart';

/// Whether FitLog keeps track of what you eat, and your daily targets
/// (DECISIONS 320).
class NutritionSettingsScreen extends ConsumerWidget {
  const NutritionSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) {
      return const Scaffold(body: PageLoading());
    }

    Future<void> update(AppSettingsTableCompanion changes) =>
        ref.read(databaseProvider).settingsDao.updateSettings(changes);

    Future<void> target(
      String title,
      String unit,
      double? current,
      AppSettingsTableCompanion Function(double?) write,
    ) async {
      final text = await promptForText(
        context,
        title: title,
        initialValue: fieldNumber(current),
        hintText: 'Leeg voor geen doel',
        problem: (value) =>
            value.trim().isEmpty ||
                parseNutritionNumber(value, above0: true) != null
            ? null
            : 'Dat is geen getal boven nul',
      );
      if (text == null) return;
      if (text.trim().isEmpty) return update(write(null));
      final value = parseNutritionNumber(text, above0: true);
      await update(write(value));
    }

    String shown(double? value, String unit) =>
        value == null ? 'Geen doel' : '${gramsNumber(value)} $unit';

    return Scaffold(
      appBar: AppBar(title: const Text('Voeding')),
      body: SettingsList(
        children: [
          SwitchListTile(
            title: const Text('Voeding bijhouden'),
            subtitle: const Text(
              'Wat je eet, per maaltijd: kcal, eiwit, koolhydraten en vet. '
              'Uit is het nergens te zien en gaat er niets meer naar Health '
              'Connect; wat je al invulde, blijft bewaard.',
            ),
            value: settings.trackNutrition,
            // Off stops writing to Health Connect as well, in the same
            // transaction: that switch is hidden with the rest (DECISIONS
            // 334).
            onChanged: (value) => value
                ? update(
                    const AppSettingsTableCompanion(
                      trackNutrition: Value(true),
                    ),
                  )
                : ref.read(nutritionHealthSyncProvider).turnNutritionOff(),
          ),
          Reveal(
            child: settings.trackNutrition
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SwitchListTile(
                        title: const Text('Producten online opzoeken'),
                        subtitle: const Text(
                          'Een barcode die niet bij je producten staat, en Zoek '
                          'online, bij Open Food Facts. Uit gaat er niets naartoe.',
                        ),
                        value: settings.nutritionOnline,
                        onChanged: (value) async {
                          // Off asks nothing; on says first what goes where.
                          if (value && !await confirmOnline(context)) return;
                          await update(
                            AppSettingsTableCompanion(
                              nutritionOnline: Value(value),
                            ),
                          );
                        },
                      ),
                      SwitchListTile(
                        title: const Text("Foto's laten schatten"),
                        subtitle: const Text(
                          'Een foto van je bord gaat naar Google Gemini voor een '
                          'schatting, met de sleutel van de coach. Alleen als je daar '
                          'zelf op tikt.',
                        ),
                        value: settings.nutritionPhotoOk,
                        onChanged: (value) async {
                          if (value && !await confirmPhoto(context, ref)) {
                            return;
                          }
                          await update(
                            AppSettingsTableCompanion(
                              nutritionPhotoOk: Value(value),
                            ),
                          );
                        },
                      ),
                      _NutritionHealthSwitch(
                        connected: settings.healthConnectEnabled,
                        enabled: settings.nutritionHealthWrite,
                      ),
                      const SectionHeader('Doelen per dag'),
                      ListTile(
                        title: const Text('Doelen berekenen'),
                        subtitle: const Text(
                          'Uit je gegevens en je training. Je doelen blijven tot je '
                          'Overnemen tikt.',
                        ),
                        trailing: const RowArrow(),
                        onTap: () => context.push(Routes.nutritionIntake),
                      ),
                      ValueRow(
                        title: 'Energie',
                        value: shown(settings.targetKcal, 'kcal'),
                        onTap: () => target(
                          'Energie per dag (kcal)',
                          'kcal',
                          settings.targetKcal,
                          (v) =>
                              AppSettingsTableCompanion(targetKcal: Value(v)),
                        ),
                      ),
                      ValueRow(
                        title: 'Eiwit',
                        value: shown(settings.targetProtein, 'g'),
                        onTap: () => target(
                          'Eiwit per dag (g)',
                          'g',
                          settings.targetProtein,
                          (v) => AppSettingsTableCompanion(
                            targetProtein: Value(v),
                          ),
                        ),
                      ),
                      ValueRow(
                        title: 'Koolhydraten',
                        value: shown(settings.targetCarbs, 'g'),
                        onTap: () => target(
                          'Koolhydraten per dag (g)',
                          'g',
                          settings.targetCarbs,
                          (v) =>
                              AppSettingsTableCompanion(targetCarbs: Value(v)),
                        ),
                      ),
                      ValueRow(
                        title: 'Vet',
                        value: shown(settings.targetFat, 'g'),
                        onTap: () => target(
                          'Vet per dag (g)',
                          'g',
                          settings.targetFat,
                          (v) => AppSettingsTableCompanion(targetFat: Value(v)),
                        ),
                      ),
                      SettingsNote(
                        'Je kan elk doel ook zelf invullen; leeg is geen doel. Met '
                        'Doelen berekenen rekent FitLog ze uit je gegevens.',
                      ),
                      // Training days, water and the reminder (DECISIONS 331-333).
                      OnPage(
                        child: _DayPlanSettings(
                          settings: settings,
                          update: update,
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

/// More on a training day, a water target, and the reminder to log.
class _DayPlanSettings extends ConsumerWidget {
  const _DayPlanSettings({required this.settings, required this.update});

  final AppSettingsRow settings;
  final Future<void> Function(AppSettingsTableCompanion) update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final extra = settings.nutritionTrainExtra;
    final water = settings.waterTargetMl;
    final minute = settings.nutritionReminderMinute;
    final time =
        '${(minute ~/ 60).toString().padLeft(2, '0')}:'
        '${(minute % 60).toString().padLeft(2, '0')}';

    Future<void> replan() => ref.read(nutritionRemindersProvider).sync();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: settingsGroups([
        const SectionHeader('Trainingsdagen'),
        ValueRow(
          title: 'Meer op trainingsdagen',
          value: extra <= 0 ? 'Uit' : '+$extra kcal',
          onTap: () async {
            final picked = await showAppSheet<int>(
              context: context,
              title: 'Meer op trainingsdagen',
              builder: (context) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final value in const [0, 100, 200, 300])
                    ListTile(
                      title: Text(value == 0 ? 'Uit' : '+$value kcal'),
                      selected: value == extra,
                      onTap: () => Navigator.of(context).pop(value),
                    ),
                ],
              ),
            );
            if (picked == null) return;
            await update(
              AppSettingsTableCompanion(nutritionTrainExtra: Value(picked)),
            );
          },
        ),
        SettingsNote(
          'Op een rustdag iets minder, zodat je week gelijk blijft. '
          'Een trainingsdag is een dag met een afgewerkte workout of een '
          'geplande sessie. Het verschil zit in de koolhydraten. Zonder '
          'kcal-doel, of als een rustdag onder de ondergrens zou zakken, '
          'verschuift er niets.',
        ),
        const SectionHeader('Water'),
        ValueRow(
          title: 'Doel per dag',
          value: water == null ? 'Geen doel' : '$water ml',
          onTap: () async {
            final text = await promptForText(
              context,
              title: 'Water per dag (ml)',
              initialValue: water?.toString() ?? '2000',
              hintText: 'Leeg voor geen doel',
              problem: (value) {
                if (value.trim().isEmpty) return null;
                final ml = int.tryParse(value.trim());
                return ml == null || ml < 100 || ml > 10000
                    ? 'Vul een getal tussen 100 en 10000 ml in'
                    : null;
              },
            );
            if (text == null) return;
            if (text.trim().isEmpty) {
              return update(
                const AppSettingsTableCompanion(waterTargetMl: Value(null)),
              );
            }
            final ml = int.tryParse(text.trim());
            await update(AppSettingsTableCompanion(waterTargetMl: Value(ml)));
          },
        ),
        const SectionHeader('Herinnering'),
        SwitchListTile(
          title: const Text('Herinnering om te loggen'),
          subtitle: const Text(
            'Een melding op het uur dat je kiest, alleen als je die dag nog '
            'niets invulde.',
          ),
          value: settings.nutritionReminder,
          onChanged: (value) async {
            if (value) {
              await NotificationService.instance.ensurePermission();
            }
            await update(
              AppSettingsTableCompanion(nutritionReminder: Value(value)),
            );
            await replan();
          },
        ),
        Reveal(
          child: settings.nutritionReminder
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ValueRow(
                      title: 'Uur',
                      value: time,
                      onTap: () async {
                        final picked = await showDayTimePicker(
                          context: context,
                          initialTime: TimeOfDay(
                            hour: minute ~/ 60,
                            minute: minute % 60,
                          ),
                          helpText: 'Herinnering om te loggen',
                        );
                        if (picked == null) return;
                        await update(
                          AppSettingsTableCompanion(
                            nutritionReminderMinute: Value(
                              picked.hour * 60 + picked.minute,
                            ),
                          ),
                        );
                        await replan();
                      },
                    ),
                    OnPage(child: _ReminderNote(style: muted)),
                  ],
                )
              : null,
        ),
      ]),
    );
  }
}

/// Whether Android lets the reminder through, asked again each time you
/// come back - from Android's settings, say (DECISIONS 333).
class _ReminderNote extends StatefulWidget {
  const _ReminderNote({required this.style});

  final TextStyle? style;

  @override
  State<_ReminderNote> createState() => _ReminderNoteState();
}

class _ReminderNoteState extends State<_ReminderNote>
    with WidgetsBindingObserver {
  late Future<bool> _allowed = NotificationService.instance.nutritionAllowed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() => _allowed = NotificationService.instance.nutritionAllowed);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _allowed,
    builder: (context, snapshot) => Padding(
      padding: const EdgeInsets.fromLTRB(
        kPageInset,
        AppSpacing.sm,
        kPageInset,
        AppSpacing.lg,
      ),
      child: Text(
        [
          if (snapshot.data == false)
            'Android laat deze melding niet door: zet de meldingen van '
                'FitLog, en het kanaal Voeding, aan in de instellingen van '
                'je toestel.',
          'FitLog plant de herinnering telkens zeven dagen vooruit. Open je '
              'de app een week niet, dan stopt ze.',
        ].join(' '),
        style: widget.style,
      ),
    ),
  );
}

/// Writing what you eat to Health Connect (DECISIONS 334).
class _NutritionHealthSwitch extends ConsumerStatefulWidget {
  const _NutritionHealthSwitch({
    required this.connected,
    required this.enabled,
  });

  final bool connected;
  final bool enabled;

  @override
  ConsumerState<_NutritionHealthSwitch> createState() =>
      _NutritionHealthSwitchState();
}

class _NutritionHealthSwitchState
    extends ConsumerState<_NutritionHealthSwitch> {
  bool _busy = false;

  Future<void> _change(bool enabled) async {
    if (_busy) return;
    setState(() => _busy = true);
    final sync = ref.read(nutritionHealthSyncProvider);
    try {
      if (!enabled) {
        await sync.disable();
      } else if (!await sync.enable() && mounted) {
        showMessage(
          context,
          MessageKind.failed,
          'Health Connect gaf geen toestemming om voeding te schrijven',
        );
      }
    } on Exception {
      if (mounted) {
        showMessage(
          context,
          MessageKind.failed,
          'Wijzigen lukte niet',
          retry: () => _change(enabled),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: const Text('Naar Health Connect schrijven'),
    subtitle: Text(
      widget.connected
          ? 'De laatste 30 dagen en nieuwe wijzigingen gaan naar Health '
                'Connect. Wat er al staat, blijft staan als je dit uitzet.'
          : 'Verbind eerst Health Connect. Wat er al staat, blijft staan '
                'als je dit uitzet.',
    ),
    value: widget.connected && widget.enabled,
    onChanged: widget.connected && !_busy ? _change : null,
  );
}

/// What goes to Open Food Facts, said before anything does (DECISIONS 320).
Future<bool> confirmOnline(BuildContext context) => confirm(
  context,
  title: 'Online opzoeken?',
  message:
      'Open Food Facts is een open databank van voedingsproducten. Scan je '
      'een barcode die niet bij je producten staat, dan zoekt FitLog hem '
      'meteen daar op; met Zoek online zoek je er op naam.\n\n'
      'Wat er vertrekt: de barcode of je zoekterm, je IP-adres, en de naam '
      'en versie van FitLog. Geen account, geen gewicht, niets van wat je '
      'at. Wat je kiest, wordt op je toestel bewaard en niet opnieuw '
      'opgezocht.',
  confirmLabel: 'Aanzetten',
);
