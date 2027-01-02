import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/ask_sheet.dart';
import '../../../core/widgets/exercise_figure.dart';
import '../../../core/widgets/rows.dart';
import '../domain/news.dart';

/// What you chose at the end of the tour.
sealed class TourAnswer {
  const TourAnswer();
}

/// The next stops.
class TourGoOn extends TourAnswer {
  const TourGoOn();
}

/// One of the stops once more.
class TourVisit extends TourAnswer {
  const TourVisit(this.item);

  final NewsItem item;
}

const _words = ['nul', 'één', 'twee', 'drie', 'vier', 'vijf'];

/// The large letters of the sheets grow along, but no further than they fit.
bool _large(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 12;

Future<T?> _sheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: builder,
    );

/// The sheet after an update. [total] is how much is new when that is more
/// than these [stops] and it is known what you had.
Future<bool?> showTourBegin(
  BuildContext context, {
  required int stops,
  int? total,
}) => _sheet<bool>(context, (context) {
  final few = stops == 1
      ? 'de grootste verandering, op haar'
      : 'de ${_words[stops]} grootste veranderingen, op hun';
  return _TourSheet(
    hero: true,
    title: total == null ? 'FitLog is vernieuwd' : '$total nieuwe dingen',
    text: total == null
        ? 'Bekijk $few eigen plek in de app. Je mag overal zelf aan zitten.'
        : 'Zoveel kwam erbij sinds je vorige versie. We beginnen met '
              '${stops == 1 ? 'het grootste, op zijn' : 'de ${_words[stops]} grootste, op hun'} '
              'eigen plek in de app.',
    answers: [
      AskButton(
        'Start de rondleiding',
        onPressed: () => Navigator.of(context).pop(true),
      ),
      AskButton(
        'Niet nu',
        weight: AskWeight.plain,
        onPressed: () => Navigator.of(context).pop(false),
      ),
    ],
  );
});

/// Once, at the start after a tour that was left halfway.
Future<bool?> showTourGoOn(BuildContext context, TourPlan plan) =>
    _sheet<bool>(context, (context) {
      final title = plan.stops[plan.at].title;
      return _TourSheet(
        title: 'Verder met de rondleiding?',
        text:
            'Je was bij ${plan.at + 1} van de ${plan.stops.length}: '
            '${title[0].toLowerCase()}${title.substring(1)}.',
        answers: [
          AskButton('Verder', onPressed: () => Navigator.of(context).pop(true)),
          AskButton(
            'Laat maar',
            weight: AskWeight.plain,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            0,
          ),
          child: TourBars(step: plan.at + 1, of: plan.stops.length),
        ),
      );
    });

/// After the last of [done]. With [more] to see, a way to go on; without,
/// the [small] things that need no stop, if there are any.
Future<TourAnswer?> showTourEnd(
  BuildContext context, {
  required List<NewsItem> done,
  required int more,
  required List<NewsItem> small,
}) => _sheet<TourAnswer>(context, (context) {
  void close([TourAnswer? answer]) => Navigator.of(context).pop(answer);
  final start = AskButton(
    'Aan de slag',
    weight: more > 0 ? AskWeight.plain : AskWeight.main,
    onPressed: close,
  );
  final rows = [
    for (final item in done)
      _Row(
        leading: Icon(
          Icons.check,
          size: 22,
          color: AppColors.successOf(context),
        ),
        text: item.short ?? item.title,
        onTap: () => close(TourVisit(item)),
      ),
  ];
  if (more > 0) {
    return _TourSheet(
      title: done.length == 1
          ? 'Dat was het grootste'
          : 'Dat waren de ${_words[done.length]} grootste',
      text:
          '${more == 1 ? 'Er is nog 1 nieuw ding. Je kunt het' : 'Er zijn nog $more nieuwe dingen. Je kunt ze'} '
          'ook later bekijken, bij Instellingen.',
      answers: [
        AskButton(
          'Nog $more bekijken',
          onPressed: () => close(const TourGoOn()),
        ),
        start,
      ],
      child: _Rows(rows),
    );
  }
  return _TourSheet(
    hero: small.isNotEmpty || !_large(context),
    title: 'Je bent weer helemaal mee',
    text: small.isNotEmpty
        ? 'Dit is ook nieuw, maar wijst zichzelf uit.'
        : 'Tik op een regel om er nog eens naartoe te gaan.',
    answers: [start],
    child: _Rows(
      small.isEmpty
          ? rows
          : [
              for (final item in small)
                _Row(leading: const NewsDot(), text: item.title),
            ],
    ),
  );
});

/// The blue dot of something that is new to you.
class NewsDot extends StatelessWidget {
  const NewsDot({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(
      color: AppColors.accentOf(context),
      shape: BoxShape.circle,
    ),
  );
}

/// How far the tour is.
class TourBars extends StatelessWidget {
  const TourBars({super.key, required this.step, required this.of});

  /// Counted from 1.
  final int step;
  final int of;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$step van $of',
    child: Row(
      spacing: AppSpacing.xs,
      children: [
        for (var i = 1; i <= of; i++)
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: i <= step
                    ? AppColors.accentOf(context)
                    : AppColors.trackOf(context),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    ),
  );
}

class _TourSheet extends StatelessWidget {
  const _TourSheet({
    required this.title,
    required this.text,
    required this.answers,
    this.hero = false,
    this.child,
  });

  /// The figure of FitLog above the words.
  final bool hero;
  final String title;
  final String text;
  final Widget? child;
  final List<Widget> answers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // What does not fit scrolls; the answers stay in sight.
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hero) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: ColoredBox(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: SizedBox(
                          height: _large(context) ? 190 : 212,
                          child: const FigureStill(movement: 'overhead_squat'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: PageTitle(
                          title,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontSize: 26,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        text,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                ?child,
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            spacing: AppSpacing.xs,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: answers,
          ),
        ),
      ],
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(children: rows),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.leading, required this.text, this.onTap});

  final Widget leading;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: 6,
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
            ),
            if (onTap != null) const RowArrow(),
          ],
        ),
      ),
    );
    return onTap == null
        ? row
        : Semantics(
            button: true,
            child: InkWell(onTap: onTap, child: row),
          );
  }
}
