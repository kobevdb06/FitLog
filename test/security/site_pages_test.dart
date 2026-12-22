import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The manual and the privacy policy: like the download page they load
/// nothing from another site, and no link on them leads nowhere.
void main() {
  String read(String path) => File('docs/$path').readAsStringSync();
  Set<String> ids(String page) => {
    for (final match in RegExp(' id="([^"]+)"').allMatches(page))
      match.group(1)!,
  };
  const pages = ['index.html', 'handleiding.html', 'privacy.html'];

  for (final name in ['handleiding.html', 'privacy.html']) {
    test('$name loads only files of the site itself', () {
      final page = read(name);
      final loaded = [
        ...RegExp('<script[^>]* src="([^"]*)"').allMatches(page),
        ...RegExp('<link[^>]* href="([^"]*)"').allMatches(page),
        ...RegExp('<img[^>]* src="([^"]*)"').allMatches(page),
      ].map((match) => match.group(1)!);
      expect(loaded, isNotEmpty);
      for (final file in loaded) {
        expect(file, isNot(contains('//')));
        expect(File('docs/$file').existsSync(), isTrue, reason: file);
        final text = read(file);
        expect(text, isNot(contains('http')), reason: file);
        expect(text, isNot(contains('fetch(')), reason: file);
        expect(text, isNot(contains('@import')), reason: file);
      }
      expect(page, isNot(contains('<iframe')));
      expect(page, isNot(contains('@import')));
      expect(page, isNot(contains('url(')));
      expect(page, isNot(contains('fetch(')));
    });
  }

  test('every link inside the site leads somewhere', () {
    for (final name in pages) {
      final page = read(name)
          .replaceAll(RegExp(r'<script>[\s\S]*?</script>'), '');
      for (final match in RegExp('href="([^"]+)"').allMatches(page)) {
        final href = match.group(1)!;
        // "#" alone is filled in by the page's own script.
        if (href == '#' || href == './' || href.contains(':')) continue;
        final [file, ...rest] = href.split('#');
        final target = file.isEmpty ? name : file;
        expect(
          File('docs/$target').existsSync(),
          isTrue,
          reason: '$name: $href',
        );
        if (rest.isNotEmpty) {
          expect(ids(read(target)), contains(rest.single), reason: href);
        }
      }
    }
  });
}
