import 'dart:convert';

import 'package:cryptography/dart.dart';

/// A short mark of an exercise's explanation: the first sixteen hex digits of
/// its SHA-256.
///
/// The catalogue carries the mark of the English text an exercise used to
/// have, not that text itself. It is enough to tell "still what the catalogue
/// shipped" from "changed by somebody", and it keeps half a megabyte out of
/// the app. Shared with `tool/build_exercise_seed.dart`, so the two cannot
/// come to disagree (DECISIONS 395).
String instructionsMark(String text) => [
  for (final byte
      in const DartSha256().hashSync(utf8.encode(text)).bytes.take(8))
    byte.toRadixString(16).padLeft(2, '0'),
].join();
