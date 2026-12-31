import 'package:fitlog/core/calc/phone_night.dart';
import 'package:fitlog/features/health/data/screen_times.dart';

/// A phone that remembers what the test says.
class FakeScreenTimes implements ScreenTimes {
  FakeScreenTimes({this.answer = ScreenAccess.granted});

  ScreenAccess answer;

  /// When someone was on the phone, from and to.
  final List<(DateTime, DateTime)> spells = [];

  int asked = 0;
  int infoOpened = 0;

  @override
  Future<ScreenAccess> access() async => answer;

  @override
  Future<bool> askAccess() async {
    asked++;
    return true;
  }

  @override
  Future<bool> openAppInfo() async {
    infoOpened++;
    return true;
  }

  @override
  Future<List<ScreenMoment>> moments({
    required DateTime from,
    required DateTime to,
  }) async {
    if (answer != ScreenAccess.granted) throw StateError('no access');
    final all = [
      for (final (on, off) in spells) ...[
        ScreenMoment(on, on: true),
        ScreenMoment(off, on: false),
      ],
    ]..sort((a, b) => a.at.compareTo(b.at));
    return [
      for (final moment in all)
        if (!moment.at.isBefore(from) && !moment.at.isAfter(to)) moment,
    ];
  }
}
