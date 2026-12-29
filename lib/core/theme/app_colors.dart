import 'package:flutter/material.dart';

/// The whole palette of the app (DECISIONS 346).
///
/// Deliberately small: calm greys carry the layout and the main action is in
/// the colour of the text. Blue is scarce: progress, the days you trained and
/// small accents. Green is only for done, recovered or better than before,
/// amber marks a personal record.
abstract final class AppColors {
  /// The accent as a line, an icon or text on the dark background. Too light
  /// for white on top: that is [accentFill].
  static const accent = Color(0xFF8DB0FF);

  /// A soft blue ground, and the text on it.
  static const accentTint = Color(0xFF26385F);
  static const onAccentTint = Color(0xFFBFD2FF);

  /// The blue of the logo, which stays what it is on every theme.
  static const brand = Color(0xFF3D7DFF);

  /// A completed set.
  static const success = Color(0xFF5BC98C);

  /// A personal record.
  static const record = Color(0xFFF5A623);

  static const danger = Color(0xFFFF8A8A);

  /// Full blue and full red with white on them, on both themes: a plate, a
  /// button that deletes (DECISIONS 305).
  static const accentFill = Color(0xFF2F6BEB);
  static const dangerFill = Color(0xFFD93036);

  /// The accent, green, amber and red as text, icons and lines on the light
  /// background, where the bright ones cannot be read (DECISIONS 305).
  static const lightAccent = Color(0xFF2563EB);

  /// The accent as small letters on a raised plane, where [lightAccent] just
  /// falls short of 4.5:1.
  static const lightAccentInk = Color(0xFF1F57D6);
  static const lightAccentTint = Color(0xFFDCE7FF);
  static const lightOnAccentTint = Color(0xFF1F55CC);
  static const lightSuccess = Color(0xFF1B7F49);
  static const lightRecord = Color(0xFF9A5B00);
  static const lightDanger = Color(0xFFC4282E);

  /// The edge of a field or a switch: 3:1 against what it holds and what
  /// it sits on (DECISIONS 305).
  static const darkEdge = Color(0xFF7A8495);
  static const lightEdge = Color(0xFF7D8696);

  /// The empty part of a bar, a slider or a switch.
  static const darkTrack = Color(0xFF364052);
  static const lightTrack = Color(0xFFD9DDE5);

  static bool _light(BuildContext context) =>
      Theme.of(context).brightness == Brightness.light;

  /// [accent] as text, an icon or a line, in the theme of [context].
  static Color accentOf(BuildContext context) =>
      _light(context) ? lightAccent : accent;

  /// [success] as text, an icon or a line, in the theme of [context].
  static Color successOf(BuildContext context) =>
      _light(context) ? lightSuccess : success;

  /// [record] as text, an icon or a line, in the theme of [context].
  static Color recordOf(BuildContext context) =>
      _light(context) ? lightRecord : record;

  /// [danger] as text, an icon or a line, in the theme of [context].
  static Color dangerOf(BuildContext context) =>
      _light(context) ? lightDanger : danger;

  /// What stands on [successOf] filled: the tick of a completed set.
  static Color onSuccessOf(BuildContext context) =>
      _light(context) ? const Color(0xFFFFFFFF) : darkBackground;

  /// The dot of a muscle that helps along, next to the [accentOf] of the one
  /// that does the work: the two blues of the figure (DECISIONS 393).
  static Color helpingMuscleOf(BuildContext context) =>
      _light(context) ? const Color(0xFF93B1F5) : const Color(0xFF5A6F9F);

  /// The bars of a chart that are behind you, next to the one of now.
  static Color pastBarOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF40598F)
      : const Color(0xFFB9CEFB);

  /// A card you hold in your hand: a step above the others in the dark, the
  /// same white in the light, where the shadow does it.
  static Color raisedOf(BuildContext context) =>
      _light(context) ? lightSurface : const Color(0xFF303A4B);

  /// The place such a card will land.
  static Color slotOf(BuildContext context) =>
      _light(context) ? const Color(0xFFE6EAF0) : const Color(0xFF151A24);

  /// The empty part of a bar or a slider, in the theme of [context].
  static Color trackOf(BuildContext context) =>
      _light(context) ? lightTrack : darkTrack;

  /// The edge of something you can tap or fill in, in the theme of [context].
  static Color edgeOf(BuildContext context) =>
      _light(context) ? lightEdge : darkEdge;

  /// The soft shadow under a card: only in light mode, where a white card
  /// on almost white needs it.
  static List<BoxShadow> cardShadowOf(BuildContext context) =>
      _light(context) ? cardShadow : const [];

  static const cardShadow = <BoxShadow>[
    BoxShadow(color: Color(0x0D1B2130), offset: Offset(0, 1), blurRadius: 2),
    BoxShadow(color: Color(0x0D1B2130), offset: Offset(0, 6), blurRadius: 20),
  ];

  /// [colour] darkened, or on a dark [ground] lightened, until it reads at
  /// 4.5:1 there: for letters in a colour that has to stay recognisable, like
  /// a muscle's.
  static Color readableOn(Color colour, Color ground) {
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);
    final towards = contrast(white, ground) > contrast(black, ground)
        ? white
        : black;
    var readable = colour;
    for (var step = 1; step <= 20 && contrast(readable, ground) < 4.5; step++) {
      readable = Color.lerp(colour, towards, step / 20)!;
    }
    return readable;
  }

  /// WCAG's contrast ratio.
  static double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
  }

  /// Superset marker colours, indexed by superset group.
  static const supersets = <Color>[
    Color(0xFF7C5CFF),
    Color(0xFF00A9A5),
    Color(0xFFE0629B),
    Color(0xFFB07D2B),
  ];

  /// The colours a routine can be given, and with it every session started
  /// from it.
  ///
  /// Stored as the position in this list, so a later change of palette
  /// reaches routines that were already coloured. A colour of your own is
  /// stored as itself, by [ownRoutineColour]: an opaque colour is a number
  /// far past the end of any list, so one column holds both (DECISIONS 354).
  static const routinePalette = <Color>[
    Color(0xFF3D7DFF), // blauw
    Color(0xFF00A9A5), // groenblauw
    Color(0xFF3BA55D), // groen
    Color(0xFFB07D2B), // amber
    Color(0xFFE0629B), // roze
    Color(0xFF7C5CFF), // paars
    Color(0xFFE5484D), // rood
    Color(0xFF8A8F98), // grijs
  ];

  static const _firstOwn = 0xFF000000;
  static const _lastOwn = 0xFFFFFFFF;

  /// Whether what is stored is a colour of your own, off the wheel.
  static bool isOwnRoutineColour(int? stored) =>
      stored != null && stored >= _firstOwn && stored <= _lastOwn;

  /// [colour] as it is stored.
  static int ownRoutineColour(Color colour) =>
      colour.withValues(alpha: 1).toARGB32();

  /// The colour for what is stored, or null when there is none or it is from
  /// a palette this version does not have.
  static Color? routineColor(int? stored) {
    if (stored == null || stored < 0) return null;
    if (stored < routinePalette.length) return routinePalette[stored];
    return isOwnRoutineColour(stored) ? Color(stored) : null;
  }

  /// The ground of a day in the calendar you trained on, in the colour of the
  /// session: as strong as the number of the day still reads on it.
  static Color dayTintOf(BuildContext context, Color colour) {
    final scheme = Theme.of(context).colorScheme;
    var alpha = _light(context) ? 0.24 : 0.40;
    var tint = Color.alphaBlend(
      colour.withValues(alpha: alpha),
      scheme.surface,
    );
    while (alpha > 0.1 && contrast(scheme.onSurface, tint) < 4.5) {
      alpha -= 0.02;
      tint = Color.alphaBlend(colour.withValues(alpha: alpha), scheme.surface);
    }
    return tint;
  }

  // --- Dark (default) -------------------------------------------------------
  static const darkBackground = Color(0xFF10141C);
  static const darkSurface = Color(0xFF1A202B);
  static const darkSurfaceHigh = Color(0xFF28303E);
  static const darkOutline = Color(0xFF262D3A);
  static const darkOnSurface = Color(0xFFF1F3F7);
  static const darkOnSurfaceMuted = Color(0xFFA0A9B8);

  // --- Light ----------------------------------------------------------------
  static const lightBackground = Color(0xFFF4F5F8);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceHigh = Color(0xFFEBEEF3);
  static const lightOutline = Color(0xFFE1E4EA);
  static const lightOnSurface = Color(0xFF1B2130);
  static const lightOnSurfaceMuted = Color(0xFF5E6675);

  /// A stable colour per muscle group, used for the exercise icons and the
  /// muscle map on the workout summary.
  /// The keys are the Dutch muscle names produced by
  /// `tool/build_exercise_seed.dart`.
  static const muscleColors = <String, Color>{
    'borst': Color(0xFFE05B5B),
    'lats': Color(0xFF3D7DFF),
    'bovenrug': Color(0xFF5A7CC0),
    'onderrug': Color(0xFF476AAE),
    'trapezius': Color(0xFF6E93E0),
    'schouders': Color(0xFFF5A623),
    'biceps': Color(0xFF7C5CFF),
    'triceps': Color(0xFF9B5CFF),
    'onderarmen': Color(0xFF6E7BFF),
    'buik': Color(0xFF00A9A5),
    'quadriceps': Color(0xFF2FBF71),
    'hamstrings': Color(0xFF1E9E5A),
    'bilspieren': Color(0xFFE0629B),
    'kuiten': Color(0xFF4CAF8A),
    'abductoren': Color(0xFFC46FB0),
    'adductoren': Color(0xFFA85FA0),
    'nek': Color(0xFF8A8F98),
  };

  /// The colour a muscle group is drawn in, everywhere.
  ///
  /// A group the user added has no entry above, and grey for all of them would
  /// make them indistinguishable from each other and from "unknown". So the
  /// name picks one: same name, same colour, on every screen and between runs.
  ///
  /// Deliberately not `hashCode` - Dart makes no promise that it is the same
  /// from one run to the next, and a muscle that changes colour when you
  /// reopen the app is worse than grey.
  static Color forMuscle(String? muscle) {
    final key = muscle?.toLowerCase();
    if (key == null || key.isEmpty) return const Color(0xFF8A8F98);

    final known = muscleColors[key];
    if (known != null) return known;

    var sum = 0;
    for (final unit in key.codeUnits) {
      sum = (sum * 31 + unit) % 0x7FFFFFFF;
    }
    return _ownMuscleColours[sum % _ownMuscleColours.length];
  }

  /// What a muscle group of your own is drawn in.
  ///
  /// The routine palette without its grey: grey is what the app uses for "no
  /// muscle", and a group that lands on it would read as nothing at all.
  static const _ownMuscleColours = <Color>[
    Color(0xFF3D7DFF),
    Color(0xFF00A9A5),
    Color(0xFF3BA55D),
    Color(0xFFB07D2B),
    Color(0xFFE0629B),
    Color(0xFF7C5CFF),
    Color(0xFFE5484D),
  ];
}
