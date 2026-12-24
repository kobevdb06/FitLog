import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/calendar.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../../backup/domain/backup_reminder.dart';
import '../../backup/presentation/backup_providers.dart';
import '../../deload/presentation/deload_banner.dart';
import '../../prompts/presentation/year_card.dart';
import 'start_days.dart';
import 'start_rows.dart';
import 'start_today.dart';
import 'today_providers.dart';
import '../../../core/widgets/appear.dart';

/// The Start tab: your week, what today is for, and the rest of your day.
///
/// The same for everybody and always in this order. It was a grid you could
/// arrange yourself, which was hardly ever used (DECISIONS 347).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).value;
    return Scaffold(
      body: SafeArea(
        // The page runs on behind the bar of a running workout.
        bottom: false,
        // A column that is always built, not a list that builds what is in
        // view: scrolled down, a list lets go of what is above it, and the
        // page jumps on the way back up while that loads again.
        child: Arriving(
          child: !ref.watch(startReadyProvider)
              ? const StillComing(child: SizedBox.expand())
              : SingleChildScrollView(
                  padding: EdgeInsets.only(
                    bottom:
                        AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          kPageInset,
                          AppSpacing.xl,
                          kPageInset,
                          AppSpacing.md,
                        ),
                        child: _Greeting(name: profile?.displayName),
                      ),
                      const StartDays(),
                      const _BackupReminderBanner(),
                      const DeloadBanner(),
                      const DeloadSuggestionCard(),
                      const SizedBox(height: AppSpacing.xl),
                      const StartToday(),
                      const YearCard(),
                      const StartRows(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.name});

  final String? name;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final salutation = hour < 6
        ? 'Goedenacht'
        : hour < 12
        ? 'Goedemorgen'
        : hour < 18
        ? 'Goedemiddag'
        : 'Goedenavond';
    final name = this.name?.trim() ?? '';
    final theme = Theme.of(context);
    // Quiet: the title of this page is what today is for.
    return Text(
      name.isEmpty ? salutation : '$salutation, $name',
      style: theme.textTheme.bodyLarge?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// One line when the backup is old or missing, and nothing at all otherwise.
///
/// Everything the app knows sits in one file on this phone. It will not nag on
/// an empty install - there is nothing to lose yet - but once there is history
/// it says so rather than letting the user find out the hard way.
class _BackupReminderBanner extends ConsumerWidget {
  const _BackupReminderBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminder = ref.watch(backupReminderProvider);
    if (reminder == BackupReminder.none) return const Reveal(child: null);
    final last = ref.watch(lastBackupAtProvider);
    return Reveal(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          0,
        ),
        child: AppCard(
          padding: EdgeInsets.zero,
          child: LooseRow(
            inset: AppSpacing.md,
            leading: Icon(
              Icons.backup_outlined,
              size: 22,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            title: reminder == BackupReminder.never
                ? 'Nog geen back-up'
                : 'Je back-up is '
                      '${Formatters.daysAgoWords(calendarDays(last!, DateTime.now()))}',
            // The first one asked for in so many words: it is what is left
            // when Android loses the keys and the twelve words are gone too
            // (DECISIONS 241).
            subtitle: reminder == BackupReminder.never
                ? 'Alles staat alleen op dit toestel. Zonder back-up is het '
                      'weg als je gsm stuk of kwijt raakt.'
                : 'Alles staat alleen op dit toestel.',
            trailing: const RowArrow(),
            onTap: () => context.push(Routes.settingsBackup),
          ),
        ),
      ),
    );
  }
}
