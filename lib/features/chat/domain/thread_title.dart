/// The name the coach gives a conversation (DECISIONS 400).
///
/// It comes along with the answer, between two marks at its end: a question
/// of its own for it would cost one of the day's requests per conversation.
library;

const String _open = '<titel>';

/// Asked for with the question, while a conversation is still called after
/// the words it started with.
const String kAskTitle =
    'Dit gesprek heeft nog geen naam. Zet na je antwoord, op de allerlaatste '
    'regel, <titel>…</titel> met waar het over gaat: 2 tot 5 woorden, zoals '
    '"Vraag over eten". Geen aanhalingstekens, geen punt, en niet de vraag '
    'zelf. Zeg er verder niets over.';

final RegExp _whole = RegExp(
  r'\s*<titel>([\s\S]*?)</titel>\s*',
  caseSensitive: false,
);
final RegExp _unfinished = RegExp(r'\s*<titel>[\s\S]*$', caseSensitive: false);

/// [raw] without the name in it, also while it is still being written: half a
/// mark at the end is no part of the answer either.
String answerWithoutTitle(String raw) {
  final text = raw.replaceAll(_whole, '\n').replaceAll(_unfinished, '');
  final at = text.lastIndexOf('<');
  final cut = at >= 0 && _open.startsWith(text.substring(at).toLowerCase())
      ? text.substring(0, at)
      : text;
  return cut == raw ? raw : cut.trim();
}

/// The name in [raw], or null when there is none worth using.
String? titleIn(String raw) {
  final said = _whole.firstMatch(raw)?.group(1);
  if (said == null) return null;
  final clean = said
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s"“”„«»*#]+|[\s"“”„«».*]+$'), '');
  // Longer is no name but a sentence, and would be cut in the panel.
  if (clean.isEmpty || clean.length > 48) return null;
  return '${clean[0].toUpperCase()}${clean.substring(1)}';
}
