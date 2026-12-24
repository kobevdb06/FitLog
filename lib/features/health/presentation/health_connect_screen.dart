import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/ask_sheet.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../../routing/routes.dart';
import '../../chat/data/links.dart';
import '../../chat/presentation/chat_providers.dart';
import '../data/health_importer.dart';
import '../data/health_source.dart';
import 'health_providers.dart';
import '../../../core/widgets/appear.dart';

/// Connecting Health Connect, and what it brings in.
class HealthConnectScreen extends ConsumerWidget {
  const HealthConnectScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final availability = ref.watch(healthAvailabilityProvider);
    final enabled = ref.watch(healthConnectEnabledProvider);
    final sync = ref.watch(healthSyncProvider);
    final syncedAt = ref.watch(settingsProvider).value?.healthConnectSyncedAt;

    return Scaffold(
      appBar: AppBar(title: const Text('Health Connect')),
      body: SettingsList(
        children: [
          SettingsNote(
            'Health Connect is de plek op je gsm waar apps als Samsung '
            'Health, Google Health en je horloge hun gegevens delen. '
            'FitLog leest er alleen uit wat hieronder staat, en het '
            'blijft op je gsm. De AI-coach ziet het alleen als je '
            'Gezondheidsgegevens delen met de coach aanzet, bij '
            'Instellingen, AI-coach.',
          ),
          if (ref.watch(linkOpenerProvider) case final opener?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => opener.openOver(kPrivacyUrl),
                  child: const Text('Privacyverklaring'),
                ),
              ),
            ),
          const SectionHeader('Wat FitLog leest'),
          for (final (icon, title, why) in _whatWeRead)
            ListTile(
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(why),
            ),
          const SectionHeader('Verbinding'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Arriving(
              child: switch (availability) {
                AsyncData(value: HealthAvailability.unavailable) => _Missing(
                  message:
                      'Health Connect staat niet op deze gsm. Op Android 14 en '
                      'nieuwer zit het ingebouwd; op oudere toestellen installeer '
                      'je het uit de Play Store.',
                  action: 'Health Connect installeren',
                  onTap: () => ref.read(healthSourceProvider).openInstall(),
                ),
                AsyncData(value: HealthAvailability.needsUpdate) => _Missing(
                  message:
                      'Health Connect is te oud voor wat FitLog vraagt. Werk het '
                      'bij in de Play Store.',
                  action: 'Health Connect bijwerken',
                  onTap: () => ref.read(healthSourceProvider).openInstall(),
                ),
                AsyncData() when !enabled => _NotConnected(busy: sync.busy),
                AsyncData() => _Connected(
                  busy: sync.busy,
                  syncedAt: syncedAt == null
                      ? null
                      : DateTime.fromMillisecondsSinceEpoch(syncedAt),
                ),
                AsyncError() => _Missing(
                  message: 'FitLog kon niet nagaan of Health Connect er is.',
                  action: 'Opnieuw proberen',
                  onTap: () => ref.invalidate(healthAvailabilityProvider),
                ),
                _ => const PageLoading(),
              },
            ),
          ),
          OnPage(
            child: Reveal(
              child:
                  enabled && availability.value == HealthAvailability.available
                  ? const _MissingAccess()
                  : null,
            ),
          ),
          OnPage(
            child: Reveal(
              child:
                  enabled && availability.value == HealthAvailability.available
                  ? const _WriteSwitch()
                  : null,
            ),
          ),
          OnPage(
            child: Reveal(
              child: switch (sync.summary) {
                final summary? => Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    0,
                  ),
                  child: Text(
                    importSummaryText(summary),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                _ => null,
              },
            ),
          ),
          OnPage(
            child: Reveal(
              child: switch (sync.error) {
                final error? => Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    0,
                  ),
                  child: InfoBanner(
                    message: error,
                    icon: Icons.error_outline,
                    color: theme.colorScheme.error,
                  ),
                ),
                _ => null,
              },
            ),
          ),
          const SectionHeader('Ochtendrapport'),
          // Set with the other notifications; it does not need Health
          // Connect, only uses it when it is there.
          ListTile(
            title: const Text('Ochtendrapport'),
            subtitle: const Text(
              'Aan- en uitzetten en het uur kiezen doe je bij Meldingen.',
            ),
            trailing: const RowArrow(),
            onTap: () => context.push(Routes.settingsNotifications),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.lg,
              kPageInset,
              0,
            ),
            child: _OwnWins(),
          ),
        ],
      ),
    );
  }
}

/// What is read, and why - the same list the user sees on Health Connect's
/// own permission screen, in FitLog's words.
const List<(IconData, String, String)> _whatWeRead = [
  (
    Icons.bedtime_outlined,
    'Slaap, met de fasen',
    'Komt vanzelf binnen, in plaats van ze elke ochtend in te typen.',
  ),
  (
    Icons.monitor_heart_outlined,
    'HRV en rusthartslag',
    'Tegenover je eigen gemiddelde: een aanwijzing of je hersteld bent.',
  ),
  (
    Icons.monitor_weight_outlined,
    'Gewicht',
    'Van een slimme weegschaal, voor je grafiek en je lichaamsgewicht.',
  ),
  (
    Icons.directions_run,
    'Loop- en fietssessies',
    'Die tellen mee voor het herstel van je benen.',
  ),
  (
    Icons.air,
    'Zuurstofsaturatie',
    'Tijdens je slaap: het gemiddelde en het laagste, bij je nacht.',
  ),
  (
    Icons.directions_walk,
    'Stappen',
    'Per dag, voor op Gezondheid en je startscherm.',
  ),
  (
    Icons.favorite_border,
    'Hartslag',
    'Tijdens je trainingen in FitLog: het gemiddelde en het hoogste staan '
        'dan bij die training. En tijdens je slaap, als je horloge zelf geen '
        'rusthartslag doorgeeft: FitLog berekent die dan uit je nacht.',
  ),
];

/// One line on what an import brought in.
String importSummaryText(ImportSummary summary) {
  final unread = summary.unread.isEmpty
      ? null
      : 'Niet gelezen: ${summary.unread.join(', ')}. FitLog vraagt het de '
            'volgende keer opnieuw.';
  if (summary.isEmpty && summary.ownNightsKept == 0) {
    return unread ?? 'Opgehaald: niets nieuws.';
  }
  String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
  final parts = [
    if (summary.nights > 0) count(summary.nights, 'nacht', 'nachten'),
    if (summary.vitalDays > 0)
      '${count(summary.vitalDays, 'dag', 'dagen')} HRV en hartslag',
    if (summary.weights > 0) count(summary.weights, 'gewicht', 'gewichten'),
    if (summary.cardio > 0)
      count(summary.cardio, 'loop of rit', 'lopen of ritten'),
    if (summary.heartRates > 0)
      'hartslag bij ${count(summary.heartRates, 'training', 'trainingen')}',
    if (summary.restingWorkedOut > 0)
      'rusthartslag van ${count(summary.restingWorkedOut, 'nacht', 'nachten')}',
    if (summary.oxygenNights > 0)
      'zuurstof van ${count(summary.oxygenNights, 'nacht', 'nachten')}',
    if (summary.stepDays > 0)
      'stappen van ${count(summary.stepDays, 'dag', 'dagen')}',
  ];
  final kept = summary.ownNightsKept + summary.ownWeightsKept;
  return [
    if (parts.isNotEmpty) 'Opgehaald: ${parts.join(', ')}.',
    if (kept > 0)
      '${count(kept, 'eigen invoer', 'eigen invoeren')} bleef staan zoals je '
          'ze zelf ingaf.',
    ?unread,
  ].join(' ');
}

class _Missing extends StatelessWidget {
  const _Missing({
    required this.message,
    required this.action,
    required this.onTap,
  });

  final String message;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(message, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton(onPressed: onTap, child: Text(action)),
      ],
    );
  }
}

class _NotConnected extends ConsumerWidget {
  const _NotConnected({required this.busy});

  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Nog niet verbonden. Health Connect vraagt je daarna per gegeven '
          'of FitLog het mag lezen.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: busy
              ? null
              : () => ref.read(healthSyncProvider.notifier).connect(),
          icon: busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.link),
          label: const Text('Verbinden'),
        ),
      ],
    );
  }
}

class _Connected extends ConsumerWidget {
  const _Connected({required this.busy, required this.syncedAt});

  final bool busy;
  final DateTime? syncedAt;

  Future<void> _disconnect(BuildContext context, WidgetRef ref) async {
    final choice = await ask<bool>(
      context,
      builder: (context) => AskSheet(
        title: 'Health Connect ontkoppelen?',
        message:
            'FitLog haalt dan niets meer op en geeft zijn toegang terug. Wat al '
            'binnenkwam, kan je houden of wissen. Wat je zelf invulde, blijft '
            'altijd staan.',
        answers: [
          AskButton(
            'Ontkoppelen',
            onPressed: () => Navigator.of(context).pop(false),
          ),
          AskButton(
            'Ontkoppelen en wissen',
            weight: AskWeight.quiet,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          AskButton(
            'Annuleren',
            weight: AskWeight.plain,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
    if (choice == null) return;
    await ref.read(healthSyncProvider.notifier).disconnect(forget: choice);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final last = syncedAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.check_circle_outline, size: 18),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                last == null
                    ? 'Verbonden.'
                    : 'Verbonden. Laatst opgehaald '
                          '${Formatters.weekdayDayMonth(last)} om '
                          '${Formatters.time(last)}.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'FitLog haalt vanzelf op als je de app opent.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: busy
              ? null
              : () => ref.read(healthSyncProvider.notifier).sync(force: true),
          icon: busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sync),
          label: const Text('Nu ophalen'),
        ),
        TextButton(
          onPressed: busy ? null : () => _disconnect(context, ref),
          child: const Text('Ontkoppelen'),
        ),
      ],
    );
  }
}

/// What Health Connect does not let FitLog read, and the way to change that.
///
/// Someone who connected before the heart rate was asked for never saw it on
/// Health Connect's screen; this is where they are told, and asked.
class _MissingAccess extends ConsumerWidget {
  const _MissingAccess();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missing = ref.watch(healthMissingAccessProvider).value ?? const [];
    if (missing.isEmpty) return const Reveal(child: null);
    final busy = ref.watch(healthSyncProvider).busy;

    return Reveal(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InfoBanner(
              icon: Icons.lock_outline,
              message:
                  'FitLog mag nog niet lezen: ${missing.join(', ')}. Wat je '
                  'weigert, blijft gewoon weg; de rest werkt zonder.',
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () => ref.read(healthSyncProvider.notifier).askAgain(),
              child: const Text('Toestemming aanpassen'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Writing finished sessions back, so other health apps see them too.
class _WriteSwitch extends ConsumerWidget {
  const _WriteSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(healthConnectWritesWorkoutsProvider);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: SettingsCard(
        children: [
          SwitchListTile(
            title: const Text('Trainingen ook naar Health Connect'),
            subtitle: const Text(
              'Een afgewerkte training verschijnt dan ook in apps als Google '
              'Health en Samsung Health, als krachttraining. Alleen de naam, het '
              'begin en het einde - geen oefeningen, sets of gewichten.',
            ),
            value: on,
            onChanged: (value) {
              final sync = ref.read(healthSyncProvider.notifier);
              if (value) {
                sync.startWriting();
              } else {
                sync.stopWriting();
              }
            },
          ),
        ],
      ),
    );
  }
}

class _OwnWins extends StatelessWidget {
  const _OwnWins();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      'Wat je zelf in FitLog invult, gaat voor. Een nacht of gewicht dat je '
      'zelf ingaf, wordt nooit overschreven, en een geïmporteerde nacht die je '
      'aanpast, wordt de jouwe.',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
