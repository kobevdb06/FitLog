import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'routes.dart';

/// Opens the running session from outside the app - the home-screen
/// shortcut, the notification, the panel - with Start underneath it.
///
/// `go` straight to the session replaced everything: there was no page
/// under it, "Verbergen" threw, and throwing the workout away stopped on
/// that throw before the session was thrown away (DECISIONS 246).
///
/// Already in it, it stays where it is: a second one on top would take two
/// times back to leave.
Future<void> openWorkoutFromOutside(GoRouter router) async {
  if (router.canPop() && _top(router) == Routes.workout) return;
  // A push builds on what the router shows, and a go lands a few frames
  // later: a push before it landed was overwritten by it. So a go only when
  // Start is not showing yet, and the push once it is. Locked, Start never
  // comes, and the lock screen takes the push anyway.
  if (_at(router) != Routes.dashboard) {
    router.go(Routes.dashboard);
    for (
      var frame = 0;
      frame < 10 && _at(router) != Routes.dashboard;
      frame++
    ) {
      await WidgetsBinding.instance.endOfFrame;
    }
  }
  router.push(Routes.workout);
}

/// Opens [route] from a notification, unless you are looking at it already:
/// a tap on the one of a running session put a second of the same on top. A
/// cardio session that is open under its last page stays there too.
void openFromNotification(GoRouter router, String route) {
  final stack = router.routerDelegate.currentConfiguration;
  if (_openUri(router).toString() == route) return;
  if (route == Routes.cardioRunning &&
      stack.matches.any((m) => m.matchedLocation == route)) {
    return;
  }
  router.push(route);
}

/// Einde of the cardio session that was just stopped, with the session under
/// it to go back to.
void openCardioEnd(GoRouter router) {
  if (router.routerDelegate.currentConfiguration.matches.any(
    (m) => m.matchedLocation == Routes.cardioEnd,
  )) {
    return;
  }
  openFromNotification(router, Routes.cardioRunning);
  router.push(Routes.cardioEnd);
}

/// The path of the page you are looking at, a pushed one too.
String openPath(GoRouter router) => _openUri(router).path;

Uri _openUri(GoRouter router) {
  final stack = router.routerDelegate.currentConfiguration;
  final top = stack.lastOrNull;
  return top is ImperativeRouteMatch ? top.matches.uri : stack.uri;
}

String? _top(GoRouter router) =>
    router.routerDelegate.currentConfiguration.lastOrNull?.matchedLocation;

String _at(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.path;
