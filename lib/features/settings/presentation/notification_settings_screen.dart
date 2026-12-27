import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/util/notification_service.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/settings_list.dart';
import '../../morning/presentation/morning_settings.dart';
import '../../prompts/domain/coach_moments.dart';
import '../../prompts/presentation/prompt_providers.dart';
import '../../review/presentation/review_providers.dart';
import '../../supplements/presentation/supplement_providers.dart';
import 'exact_timer_tile.dart';
import 'live_update_tile.dart';
import 'settings_tiles.dart';
import '../../../core/widgets/appear.dart';
import '../../../routing/routes.dart';

String _clock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// Everything that sounds or notifies, in one place: during a session, and at
/// the times you set.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;

    if (settings == null) {
      return const Scaffold(body: PageLoading());
    }

    Future<void> update(AppSettingsTableCompanion changes) =>
        ref.read(databaseProvider).settingsDao.updateSettings(changes);

    return Scaffold(
      appBar: AppBar(title: const Text('Meldingen')),
      body: SettingsList(
        children: [
          const NotificationsOffBanner(),
          const SectionHeader('Tijdens een training'),
          SwitchListTile(
            title: const Text('Geluid bij einde rust en cardiodoel'),
            subtitle: const Text('Uit: alleen trillen.'),
            value: settings.restSoundEnabled,
            onChanged: (value) => update(
              AppSettingsTableCompanion(restSoundEnabled: Value(value)),
            ),
          ),
          SwitchListTile(
            title: const Text('Klik bij het afvinken van een set'),
            value: settings.setCheckSoundEnabled,
            onChanged: (value) => update(
              AppSettingsTableCompanion(setCheckSoundEnabled: Value(value)),
            ),
          ),
          SwitchListTile(
            title: const Text('Melding bij een nieuw record'),
            value: settings.prAlertEnabled,
            onChanged: (value) =>
                update(AppSettingsTableCompanion(prAlertEnabled: Value(value))),
          ),
          const LiveUpdateTile(),
          const SectionHeader('Op vaste tijden'),
          const ExactTimerTile(),
          const MorningReportSettings(),
          SwitchListTile(
            title: const Text('Weekoverzicht'),
            subtitle: const Text('Zondag vanaf 20:00, met je week op een rij.'),
            value: settings.weekReviewNotify,
            onChanged: (value) => value
                ? ref.read(weekNotifyProvider).enable()
                : ref.read(weekNotifyProvider).disable(),
          ),
          SwitchListTile(
            title: const Text('Supplementen'),
            subtitle: const Text(
              'Op het uur, met Genomen en Over 30 min. Wat je al afvinkte, '
              'komt niet.',
            ),
            value: settings.supplementReminders,
            onChanged: (value) async {
              await update(
                AppSettingsTableCompanion(supplementReminders: Value(value)),
              );
              if (value) await NotificationService.instance.ensurePermission();
              await ref.read(supplementRemindersProvider).sync();
            },
          ),
          ListTile(
            title: const Text('Voeding'),
            subtitle: Text(
              settings.nutritionReminder
                  ? 'Vanaf ${_clock(settings.nutritionReminderMinute)}, als je '
                        'die dag nog niets invulde.'
                  : 'Uit.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(Routes.nutritionSettings),
          ),
          if (ref.watch(momentPromptsProvider).value case final prompts?)
            ListTile(
              title: const Text('Coach'),
              subtitle: Text(switch (prompts
                  .where((p) => p.enabled && p.moment.notifies)
                  .length) {
                0 => 'Geen geplande prompts met een melding.',
                1 => '1 geplande prompt met een melding.',
                final n => '$n geplande prompts met een melding.',
              }),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.coachPrompts),
            ),
        ],
      ),
    );
  }
}
