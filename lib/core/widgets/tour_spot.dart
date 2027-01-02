import 'package:flutter/widgets.dart';

import '../theme/app_spacing.dart';

/// A place in a screen that the tour after an update can light up
/// (DECISIONS 406). It has an [id] that never changes, so it is found
/// wherever the screen puts it.
class TourSpot extends StatefulWidget {
  const TourSpot({
    super.key,
    required this.id,
    this.radius = AppSpacing.radiusLg,
    required this.child,
  });

  final String id;

  /// How round the light around it is.
  final double radius;
  final Widget child;

  static final Map<String, Set<_TourSpotState>> _there = {};

  /// The spot called [id] on the page that shows, or null while there is
  /// none.
  static TourSpotPlace? find(String id) {
    for (final spot in _there[id] ?? const <_TourSpotState>{}) {
      final box = spot.context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      if (box.size.isEmpty) continue;
      return TourSpotPlace(
        context: spot.context,
        box: box,
        radius: spot.widget.radius,
        covered: !(ModalRoute.isCurrentOf(spot.context) ?? true),
      );
    }
    return null;
  }

  @override
  State<TourSpot> createState() => _TourSpotState();
}

/// Where a [TourSpot] is right now.
class TourSpotPlace {
  const TourSpotPlace({
    required this.context,
    required this.box,
    required this.radius,
    required this.covered,
  });

  final BuildContext context;
  final RenderBox box;
  final double radius;

  /// Something lies over its page: a sheet, a question.
  final bool covered;
}

class _TourSpotState extends State<TourSpot> {
  void _add(String id) =>
      TourSpot._there.putIfAbsent(id, () => <_TourSpotState>{}).add(this);

  void _remove(String id) {
    final spots = TourSpot._there[id]?..remove(this);
    if (spots != null && spots.isEmpty) TourSpot._there.remove(id);
  }

  @override
  void initState() {
    super.initState();
    _add(widget.id);
  }

  @override
  void didUpdateWidget(TourSpot old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    _remove(old.id);
    _add(widget.id);
  }

  @override
  void dispose() {
    _remove(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
