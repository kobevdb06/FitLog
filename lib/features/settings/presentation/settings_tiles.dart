import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/util/notification_service.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';

part 'settings_tiles.g.dart';

/// A setting whose choices sit under its name instead of beside it.
///
/// A ListTile hands its trailing widget as much width as it asks for and
/// squeezes the title into whatever is left. Six segments leave so little that
/// the title wrapped to one letter per line - a column of single characters
/// down the screen.
///
/// Putting the choices on their own line means no number of options, no font
/// size and no translation can do that again.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.values,
    required this.label,
    required this.selected,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final List<T> values;
  final String Function(T) label;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.bodyLarge),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          // The full width, shared evenly: every choice in sight on a
          // narrow phone with a large font.
          ChoiceBar<T>(
            values: values,
            label: label,
            selected: selected,
            onChanged: onChanged,
            onCard: true,
          ),
        ],
      ),
    );
  }
}

/// Says so when Android keeps FitLog's notifications back, with the way to
/// let them through.
///
/// Without them the rest timer stays silent when the phone is away and no
/// standing notification appears during a workout - and nothing else in the
/// app would ever mention it, which is how it went unnoticed for a fortnight.
class NotificationsOffBanner extends OnPage {
  const NotificationsOffBanner({super.key})
    : super(child: const _NotificationsOff());
}

/// Whether Android lets FitLog's notifications through.
@riverpod
Future<bool> notificationsAllowed(Ref ref) =>
    NotificationService.instance.isAllowed;

class _NotificationsOff extends ConsumerStatefulWidget {
  const _NotificationsOff();

  @override
  ConsumerState<_NotificationsOff> createState() => _NotificationsOffState();
}

class _NotificationsOffState extends ConsumerState<_NotificationsOff>
    with WidgetsBindingObserver {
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

  /// Back from Android's page: they may have been switched on there.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(notificationsAllowedProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Reveal(
      child: ref.watch(notificationsAllowedProvider).value == false
          ? SettingsCard(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Meldingen staan uit',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Android houdt alles van FitLog tegen: je rust, je '
                        'lopende training en je herinneringen.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton(
                        onPressed: () async {
                          await NotificationService.instance.switchOn();
                          ref.invalidate(notificationsAllowedProvider);
                        },
                        child: const Text('Aanzetten'),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : null,
    );
  }
}
