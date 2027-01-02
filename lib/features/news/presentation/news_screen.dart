import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../../routing/router.dart';
import '../../../routing/routes.dart';
import '../domain/news.dart';
import 'tour_controller.dart';
import 'tour_sheets.dart';

/// Instellingen → Wat is er nieuw: every version with what came in it, and
/// the way back into the tour (DECISIONS 406).
class NewsScreen extends ConsumerWidget {
  const NewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) return const Scaffold(body: PageLoading());

    final theme = Theme.of(context);
    final news = ref.watch(newsProvider);
    final before = settings.newsBefore;
    final fresh = before == null ? 0 : newsAfter(before, news: news).length;
    bool isFresh(NewsVersion version) =>
        before != null && isLater(version.version, before);

    final versions = [
      for (final version in news)
        if (version.items.isNotEmpty) version,
    ];

    return Scaffold(
      appBar: AppBar(title: const BarTitle('Wat is er nieuw')),
      body: SettingsList(
        children: [
          if (fresh > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.sm,
                AppSpacing.xl,
                0,
              ),
              child: Row(
                children: [
                  const NewsDot(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '$fresh nieuw sinds je vorige versie',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              0,
            ),
            child: FilledButton.icon(
              onPressed: () => ref.read(tourProvider.notifier).startAgain(),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, AppSpacing.mainButton),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 22),
              label: const Text('Start de rondleiding'),
            ),
          ),
          for (final (i, version) in versions.indexed) ...[
            if (i > 0 && isFresh(versions[i - 1]) && !isFresh(version))
              const OnPage(child: _KnownLine()),
            SectionHeader(
              version.version,
              note: Formatters.dayMonthWords(version.date),
            ),
            for (final item in version.items)
              _NewsRow(item: item, fresh: isFresh(version)),
          ],
        ],
      ),
    );
  }
}

class _NewsRow extends ConsumerWidget {
  const _NewsRow({required this.item, required this.fresh});

  final NewsItem item;
  final bool fresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LooseRow(
    title: item.title,
    subtitle: item.line,
    inset: kCardInset,
    leading: fresh ? const NewsDot() : null,
    trailing: item.isBig ? const RowArrow() : null,
    onTap: item.isBig
        ? () {
            // Held: this page goes away with the tour.
            final router = ref.read(routerProvider);
            ref
                .read(tourProvider.notifier)
                .visit(item, back: () async => router.go(Routes.news));
          }
        : null,
  );
}

/// Everything above it is new to you; what is below you knew already.
class _KnownLine extends StatelessWidget {
  const _KnownLine();

  @override
  Widget build(BuildContext context) {
    final colour = AppColors.accentOf(context);
    final line = Expanded(child: Container(height: 1, color: colour));
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        0,
      ),
      child: LayoutBuilder(
        builder: (context, space) => Row(
          children: [
            line,
            const SizedBox(width: AppSpacing.md),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: space.maxWidth * 0.75),
              child: Text(
                'Hierboven is nieuw voor jou',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colour),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            line,
          ],
        ),
      ),
    );
  }
}
