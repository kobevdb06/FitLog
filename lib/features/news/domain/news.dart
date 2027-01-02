/// Everything that is new in FitLog, version by version: the one list that
/// the tour after an update and *Wat is er nieuw* both read (DECISIONS 406).
///
/// FitLog does not notice by itself that something is new. Who builds
/// something adds it here, with the version it comes in; the tests fail for a
/// version that is not in the list.
library;

import 'dart:math' show min;

import '../../../routing/routes.dart';

/// One thing that is new.
class NewsItem {
  const NewsItem({
    required this.id,
    required this.title,
    this.line,
    this.short,
    this.rank = 100,
    this.stop,
  });

  /// Never changes, and is never used again: what you have seen is kept by
  /// it.
  final String id;

  final String title;

  /// A few more words, under the title in *Wat is er nieuw*.
  final String? line;

  /// The title where there is little room: the end of the tour.
  final String? short;

  /// The lower, the sooner in the tour: the largest change comes first.
  final int rank;

  /// Where the tour shows it. Null for something small, that only stands in
  /// the list.
  final NewsStop? stop;

  bool get isBig => stop != null;
}

/// One stop of the tour: a page, and the place on it that is lit.
class NewsStop {
  const NewsStop({
    required this.route,
    required this.spot,
    required this.text,
    this.title,
    this.attempt,
    this.ring,
    this.doneSpot,
    this.toCard = false,
    this.cardLow = false,
    this.isTab = false,
  });

  /// The page, or a page with an example ([Routes.tourExample]).
  final String route;

  /// A tab rather than a page over the tabs.
  final bool isTab;

  /// The id of the `TourSpot` that is lit.
  final String spot;

  /// The id of the one with a line around it, if any: where to tap.
  final String? ring;

  /// What is lit once it was tried, when that is something else.
  final String? doneSpot;

  /// Whether the light of [doneSpot] goes on down to the card.
  final bool toCard;

  /// The card at the bottom of the screen, rather than next to the light.
  final bool cardLow;

  /// Above the card, when it is not the title of the item.
  final String? title;
  final String text;

  /// What to try for yourself. What is said when it worked is
  /// `tourDoneProvider`.
  final String? attempt;
}

/// The news of one version. Without [items] it is a version in which nothing
/// changed that you would notice.
class NewsVersion {
  const NewsVersion(this.version, this.date, this.items);

  final String version;
  final DateTime date;
  final List<NewsItem> items;
}

/// How many stops the tour makes before it asks whether you want to go on.
const int kStopsAtATime = 5;

/// The newest version first.
final List<NewsVersion> kNews = [
  // Signed with the second key as well (DECISIONS 407): nothing to see.
  NewsVersion('1.93.1', DateTime(2027, 1, 2), const []),
  // Only the tour itself, and you are looking at that.
  NewsVersion('1.93.0', DateTime(2027, 1, 2), const []),
  NewsVersion('1.92.0', DateTime(2027), const [
    NewsItem(
      id: 'nacht-gsm',
      title: 'Je nacht vult zich vanzelf in',
      short: 'Je nacht vanzelf',
      line: 'Ook zonder horloge',
      rank: 40,
      stop: NewsStop(
        route: Routes.muscleRecovery,
        spot: 'nacht-gsm',
        ring: 'nacht-gsm',
        text:
            'FitLog kijkt hoelang je scherm uit bleef. Het staat uit tot jij '
            'het aanzet.',
        attempt: 'Zet het hier aan, of ga verder',
      ),
    ),
  ]),
  NewsVersion('1.91.0', DateTime(2026, 12, 30), [
    NewsItem(
      id: 'coach-training',
      title: 'De coach past je training aan',
      line: 'Jij beslist met Toepassen',
      rank: 30,
      stop: NewsStop(
        route: Routes.tourExample('coach'),
        spot: 'voorbeeld-voorstel',
        ring: 'voorbeeld-toepassen',
        cardLow: true,
        text:
            'Hij stelt voor, jij beslist. Dit is een voorbeeld: er verandert '
            'niets in je logboek.',
        attempt: 'Probeer het: tik op Toepassen',
      ),
    ),
    const NewsItem(id: 'gesprek-naam', title: 'Gesprekken met een naam'),
    const NewsItem(
      id: 'datum-uur-getal',
      title: 'Datum, uur en getal in één stijl',
    ),
  ]),
  NewsVersion('1.90.0', DateTime(2026, 12, 29), const [
    NewsItem(
      id: 'eigen-oefening',
      title: 'Eigen oefening met plaatjes',
      line: 'Kies spieren en materiaal',
      rank: 60,
      stop: NewsStop(
        route: Routes.exerciseNew,
        spot: 'eigen-spieren',
        text:
            "Kies de spieren en het materiaal met een plaatje. Met twee "
            "foto's speelt je oefening zich ook af.",
      ),
    ),
  ]),
  NewsVersion('1.89.1', DateTime(2026, 12, 28), const [
    NewsItem(
      id: 'materiaal',
      title: 'Kies je materiaal met plaatjes',
      rank: 70,
      stop: NewsStop(
        route: Routes.exercises,
        spot: 'oefeningen-materiaal',
        ring: 'oefeningen-materiaal',
        text:
            'Alleen oefeningen met halters, of net op toestellen? Met deze '
            'knop kies je waarmee je traint.',
      ),
    ),
  ]),
  NewsVersion('1.87.0', DateTime(2026, 12, 28), [
    NewsItem(
      id: 'figuur-3d',
      title: 'Oefeningen bewegen in 3D',
      short: 'Oefeningen in 3D',
      line: 'De figuur doet het voor',
      rank: 20,
      stop: NewsStop(
        route: Routes.exerciseDetail(kTourExerciseId),
        spot: 'oefening-figuur',
        text:
            'De figuur doet de oefening voor. Blauw zijn de spieren die '
            'werken.',
      ),
    ),
    const NewsItem(
      id: 'zoek-op-lichaam',
      title: 'Zoek op je lichaam',
      line: 'Tik een spier aan',
      rank: 10,
      stop: NewsStop(
        route: Routes.exercises,
        spot: 'oefeningen-borst',
        ring: 'oefeningen-borst',
        doneSpot: 'oefeningen-spieren',
        toCard: true,
        text: 'Tik een spier aan en je ziet alleen de oefeningen daarvoor.',
        attempt: 'Probeer het: tik op Borst',
      ),
    ),
    const NewsItem(id: 'uitleg-nederlands', title: 'Uitleg in het Nederlands'),
  ]),
  NewsVersion('1.86.0', DateTime(2026, 12, 27), [
    NewsItem(
      id: 'melding-volgende-set',
      title: 'Meldingen kennen je volgende set',
      rank: 80,
      stop: NewsStop(
        route: Routes.tourExample('melding'),
        spot: 'voorbeeld-melding',
        text:
            'Is je rust voorbij, dan zegt de melding welke set volgt. Met '
            'Klaar vink je hem af, zonder FitLog te openen.',
      ),
    ),
    const NewsItem(
      id: 'geschiedenis-kolommen',
      title: 'Geschiedenis in kolommen',
    ),
  ]),
  NewsVersion('1.85.0', DateTime(2026, 12, 25), [
    const NewsItem(
      id: 'cardio',
      title: 'Cardio',
      line: 'Met de toestellen van je fitness',
      rank: 50,
      stop: NewsStop(
        route: Routes.train,
        isTab: true,
        spot: 'trainen-cardio',
        ring: 'trainen-cardio',
        cardLow: true,
        title: 'Cardio hoort er nu bij',
        text: 'Kies de toestellen van jouw fitness. FitLog houdt de tijd bij.',
      ),
    ),
    NewsItem(
      id: 'dropset',
      title: 'Een dropset hangt aan zijn set',
      rank: 90,
      stop: NewsStop(
        route: Routes.tourExample('dropset'),
        spot: 'voorbeeld-dropset',
        ring: 'voorbeeld-vink',
        text:
            'Een lijn toont bij welke set een drop hoort. Dit is een '
            'voorbeeld: er verandert niets in je logboek.',
        attempt: 'Probeer het: vink set 3 af',
      ),
    ),
    NewsItem(
      id: 'training-widget',
      title: 'Je training op je beginscherm',
      line: 'Een widget',
      rank: 95,
      stop: NewsStop(
        route: Routes.tourExample('widget'),
        spot: 'voorbeeld-widget',
        text:
            'Hou je beginscherm ingedrukt, kies Widgets en dan FitLog. Met '
            'Start begint je training meteen.',
      ),
    ),
  ]),
  NewsVersion('1.83.1', DateTime(2026, 12, 24), [
    NewsItem(
      id: 'stilstand',
      title: 'Wat je doet als een oefening stilstaat',
      rank: 110,
      stop: NewsStop(
        route: Routes.tourExample('stilstand'),
        spot: 'voorbeeld-stilstand',
        text:
            'FitLog doet één voorstel, uit je eigen cijfers. Je vindt het bij '
            'Voortgang zodra een oefening stilstaat.',
      ),
    ),
    const NewsItem(
      id: 'overzicht',
      title: 'Week, maand en jaar op één plek',
      rank: 120,
      stop: NewsStop(
        route: Routes.weekReview,
        spot: 'overzicht-periode',
        text:
            'Kies bovenaan een week, een maand of een jaar. Je vindt dit bij '
            'Voortgang.',
      ),
    ),
  ]),
];

/// The exercise of the figure: Barbell Bench Press.
const String kTourExerciseId = '06b653cb-e0ed-597f-9b1a-d7a95fe355e3';

/// Whether version [a] came after [b]: `1.100.0` after `1.99.2`.
bool isLater(String a, String b) {
  List<int> parts(String version) => [
    for (final part in version.split('.')) int.tryParse(part) ?? 0,
  ];
  final x = parts(a);
  final y = parts(b);
  for (var i = 0; i < 3; i++) {
    final m = i < x.length ? x[i] : 0;
    final n = i < y.length ? y[i] : 0;
    if (m != n) return m > n;
  }
  return false;
}

/// What came after version [before], the newest first; all of it when that
/// is not known.
List<NewsItem> newsAfter(String? before, {List<NewsVersion>? news}) => [
  for (final version in news ?? kNews)
    if (before == null || isLater(version.version, before)) ...version.items,
];

/// The stops of a tour, and where it stands.
class TourPlan {
  const TourPlan({
    required this.stops,
    required this.at,
    required this.earlier,
    required this.later,
    required this.small,
  });

  /// The stops of this time: [kStopsAtATime] at most.
  final List<NewsItem> stops;

  /// The one to go on with, in [stops].
  final int at;

  /// How many stops came before these.
  final int earlier;

  /// How many come after them.
  final int later;

  /// What has no stop, shown at the very end.
  final List<NewsItem> small;

  /// How much is left after these stops.
  int get rest => later + small.length;

  /// How much is new in all.
  int get total => earlier + stops.length + rest;
}

/// Where the tour along [items] goes on for someone who saw [seen]. Null
/// when there is no stop left. What [skip] says is left out: it is switched
/// on already.
///
/// The order never depends on what was seen, so a tour that was left halfway
/// goes on with the same five.
TourPlan? planTour(
  List<NewsItem> items, {
  Set<String> seen = const {},
  bool Function(NewsItem item)? skip,
}) {
  final stops = [
    for (final item in items)
      if (item.isBig &&
          (seen.contains(item.id) || !(skip?.call(item) ?? false)))
        item,
  ]..sort((a, b) => a.rank.compareTo(b.rank));
  final next = stops.indexWhere((item) => !seen.contains(item.id));
  if (next < 0) return null;
  final from = next - next % kStopsAtATime;
  final to = min(from + kStopsAtATime, stops.length);
  return TourPlan(
    stops: stops.sublist(from, to),
    at: next - from,
    earlier: from,
    later: stops.length - to,
    small: [
      for (final item in items)
        if (!item.isBig) item,
    ],
  );
}
