import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../../routing/routes.dart';
import '../../progress/presentation/recovery_providers.dart';
import '../../progress/presentation/sleep_section.dart';
import '../data/screen_times.dart';
import 'phone_sleep_providers.dart';

/// The night from the screen of this phone: what FitLog reads for it, the
/// way to let it, and - once on - what it found (DECISIONS 405).
class PhoneSleepScreen extends ConsumerWidget {
  const PhoneSleepScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(screenAccessProvider).value;
    final enabled = ref.watch(settingsProvider).value?.phoneSleepEnabled;

    return Scaffold(
      appBar: AppBar(title: const Text('Slaap met je gsm')),
      body: access == null || enabled == null
          ? const PageLoading()
          : switch (access) {
              ScreenAccess.unsupported => const EmptyState(
                icon: Icons.phone_android_outlined,
                title: 'Niet op deze gsm',
                message:
                    'Je gsm onthoudt niet wanneer je scherm aan en uit ging. '
                    'Dat kan vanaf Android 9.',
              ),
              // Let in, and switched off here: the switch, not the story.
              ScreenAccess.granted => _LetIn(enabled: enabled),
              ScreenAccess.missing => const _Ask(),
            },
    );
  }
}

/// Before Android lets FitLog in: what it is for and what is read.
class _Ask extends ConsumerWidget {
  const _Ask();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shared = ref.watch(settingsProvider).value?.coachSeesHealth ?? false;
    return ListView(
      padding: EdgeInsets.only(
        bottom: AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        const OpeningSentence(
          'Je nacht staat er al als je opstaat',
          more:
              "FitLog kijkt 's ochtends hoe lang je scherm uit bleef en vult "
              'je nacht in. Klopt het niet, dan pas je het aan.',
        ),
        const SectionHeader('Wat FitLog leest'),
        CardRows(
          children: [
            const _Reads(
              Icons.phone_android_outlined,
              'Wanneer je scherm aan en uit ging',
              'De langste rust in de nacht is je slaap.',
            ),
            const _Reads(
              Icons.visibility_off_outlined,
              'Niet welke apps je gebruikt',
              'Android geeft dat mee, maar FitLog slaat het over en bewaart '
                  'het niet.',
            ),
            if (shared)
              const _Reads(
                Icons.lock_outline,
                'Alleen je nacht blijft bewaard',
                'Twee tijden. De coach mag ze lezen, want je deelt je '
                    'gezondheidsgegevens met hem.',
              )
            else
              const _Reads(
                Icons.lock_outline,
                'Het blijft op je gsm',
                'FitLog bewaart alleen je nacht: twee tijden.',
              ),
          ],
        ),
        const _Quiet('Android noemt dit Gebruikstoegang. Zet FitLog daar aan.'),
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  if (await ref.read(phoneSleepProvider.notifier).enable()) {
                    return;
                  }
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Je gsm heeft geen scherm voor Gebruikstoegang.',
                      ),
                    ),
                  );
                },
                child: const Text('Toegang geven'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton(
                onPressed: () => _showRefused(context, ref),
                child: const Text('Het lukt niet'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Android refuses this access to an app that did not come from a store,
/// until the user allows it on the page about that app.
Future<void> _showRefused(BuildContext context, WidgetRef ref) =>
    showAppSheet<void>(
      context: context,
      large: true,
      title: 'Houdt Android het tegen?',
      note: const Text(
        'Dat doet Android bij apps die niet uit de Play Store komen.',
      ),
      builder: (context) => const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Step(
            1,
            'Probeer FitLog eerst aan te zetten',
            'Pas als Android het geweigerd heeft, verschijnt de keuze van '
                'stap 2.',
          ),
          _Step(
            2,
            'Open de app-info van FitLog',
            'Tik rechtsboven op de drie puntjes en kies Beperkte '
                'instellingen toestaan.',
          ),
          _Step(
            3,
            'Kom terug en geef de toegang',
            'Dit hoef je maar één keer te doen.',
          ),
        ],
      ),
      footer: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          0,
        ),
        child: FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            ref.read(screenTimesProvider).openAppInfo();
          },
          child: const Text('App-info openen'),
        ),
      ),
    );

/// With access: the switch, and the nights that came in this way.
class _LetIn extends ConsumerWidget {
  const _LetIn({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.read(phoneSleepProvider.notifier);
    final looked = ref.watch(phoneSleepProvider) != null;
    final found = [
      for (final row
          in (ref.watch(sleepEntriesProvider).value ?? const []).reversed)
        if (row.source == kPhoneNight) row,
    ].take(3).toList();

    return SettingsList(
      children: [
        SwitchListTile(
          title: const Text('Je nacht vanzelf invullen'),
          subtitle: const Text('Elke ochtend, als je FitLog opent.'),
          value: enabled,
          onChanged: (on) => on ? phone.enable() : phone.disable(),
        ),
        OnPage(
          child: Reveal(
            child: !enabled
                ? null
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader('Al gevonden'),
                      if (found.isEmpty)
                        CardRows(
                          children: [
                            LooseRow(
                              title: 'Nog geen nacht',
                              subtitle: looked
                                  ? 'Morgenochtend kijkt FitLog opnieuw.'
                                  : null,
                              inset: kCardInset,
                            ),
                          ],
                        )
                      else
                        CardRows(
                          children: [
                            for (final row in found) _FoundNight(row),
                            CardLink(
                              'Alle nachten',
                              onTap: () => context.push(Routes.sleepWeeks),
                            ),
                          ],
                        ),
                    ],
                  ),
          ),
        ),
        const OnPage(
          child: _Quiet(
            'Wat je zelf invult, blijft altijd staan. Een nacht van je '
            'horloge gaat ook voor.',
          ),
        ),
        const OnPage(
          child: _Quiet(
            'Je gsm meet niet of je echt slaapt, alleen of je scherm uit '
            'was. Lig je lang wakker, dan telt dat mee.',
          ),
        ),
      ],
    );
  }
}

class _FoundNight extends ConsumerWidget {
  const _FoundNight(this.row);

  final SleepEntryRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asleep = DateTime.fromMillisecondsSinceEpoch(row.fellAsleepAt);
    final woke = DateTime.fromMillisecondsSinceEpoch(row.wokeAt);
    return LooseRow(
      title: Formatters.longDayInList(woke),
      subtitle: '${Formatters.time(asleep)} tot ${Formatters.time(woke)}',
      value: nightLength(woke.difference(asleep)),
      inset: kCardInset,
      onTap: () => editNight(context, ref, wakeDay: woke, existing: row),
    );
  }
}

class _Reads extends StatelessWidget {
  const _Reads(this.icon, this.title, this.why);

  final IconData icon;
  final String title;
  final String why;

  @override
  Widget build(BuildContext context) => LooseRow(
    leading: Icon(
      icon,
      size: 22,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    title: title,
    subtitle: why,
    inset: kCardInset,
  );
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kPageInset,
        AppSpacing.md,
        kPageInset,
        0,
      ),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.title, this.more);

  final int number;
  final String title;
  final String more;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: kPageInset,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            child: Text(
              '$number',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
              textScaler: TextScaler.noScaling,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodyLarge),
                Text(
                  more,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
