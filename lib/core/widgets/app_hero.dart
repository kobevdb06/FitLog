import 'package:flutter/widgets.dart';

import '../theme/app_motion.dart';

/// A picture that flies from one screen to the next - from a list to its
/// own page - instead of being replaced by a new one (DECISIONS 311).
///
/// With less motion asked for it does not fly: it is simply there on the
/// next screen. [tag] must be unique on a screen; two the same is an error,
/// so a picture that can show twice gets a hero in one place only.
class AppHero extends StatelessWidget {
  const AppHero({super.key, required this.tag, required this.child});

  final Object tag;
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !AppMotion.reduced(context),
    child: Hero(tag: tag, child: child),
  );
}
