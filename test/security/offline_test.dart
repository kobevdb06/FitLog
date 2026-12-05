import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The promise the whole app rests on, and the one door in it.
///
/// Until the AI coach, FitLog could not reach the network at all: the release
/// build stripped the INTERNET permission, so the claim was structural. The
/// coach needs the permission, and an Android permission is decided when the
/// app is built, not when a user decides they want a coach - so it is there
/// for everyone, including everyone who never enters an API key.
///
/// What replaces the old guarantee is this: exactly one file in `lib/` can
/// open a connection, it talks to exactly one host, and these tests fail the
/// moment a second one appears. That is what keeps "de app praat met niemand"
/// true for everything that is not the coach.
void main() {
  String read(String path) => File(path).readAsStringSync();

  const main = 'android/app/src/main/AndroidManifest.xml';
  const client = 'lib/features/chat/data/ai_client.dart';

  /// Every .dart file under lib/, path and source.
  Iterable<(String, String)> sources() sync* {
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      yield (entity.path.replaceAll(r'\', '/'), entity.readAsStringSync());
    }
  }

  test('the app declares internet once, and says why', () {
    final manifest = read(main);
    expect(
      RegExp('android.permission.INTERNET').allMatches(manifest).length,
      1,
    );
    expect(manifest, contains('AI coach'));
    expect(manifest, contains('Open Food Facts'));
  });

  test('the QR scanner sends Google nothing about its use', () {
    // ML Kit, under the scanner, logs every scan for Google - and on the
    // emulator it sent the batch to firebaselogging.googleapis.com, with no
    // key in the app (DECISIONS 266). Without the backend that carries it,
    // the logged events are dropped on the phone.
    final manifest = read(main);
    expect(
      manifest,
      contains('xmlns:tools="http://schemas.android.com/tools"'),
    );
    final remove = RegExp(
      r'<meta-data\s+android:name="backend:com\.google\.android\.'
      r'datatransport\.cct\.CctBackendFactory"\s+tools:node="remove"\s*/>',
    );
    expect(remove.hasMatch(manifest), isTrue);
  });

  test('the release build no longer strips it', () {
    // It used to, which is why the file is still there: it is where a
    // permission a dependency drags in would be removed again.
    const release = 'android/app/src/release/AndroidManifest.xml';
    expect(read(release), isNot(contains('tools:node="remove"')));
  });

  test('exactly one file in the app can speak a network protocol', () {
    final banned = RegExp(
      r"""import\s+'(package:(http|dio|web_socket_channel|grpc)/|dart:html)""",
    );

    final offenders = <String>[];
    for (final (path, source) in sources()) {
      final speaks =
          banned.hasMatch(source) ||
          source.contains('HttpClient(') ||
          source.contains('Socket.connect');
      if (speaks && path != client) offenders.add(path);
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'only $client may reach the network. Anything else that needs data '
          'from outside the device is a feature this app does not have.',
    );
  });

  test('and it can only reach the services it was written for', () {
    final source = read(client);

    // Written down once each, not assembled from parts at runtime. Two
    // addresses per service: where a question goes, and where the list of
    // models it may use comes from.
    final urls = RegExp(r"'https?://[^']+'").allMatches(source);
    expect(urls.map((m) => m.group(0)).toSet(), {
      "'https://api.anthropic.com/v1/messages'",
      "'https://generativelanguage.googleapis.com/v1beta/models'",
      "'https://api.anthropic.com/v1/models?limit=100'",
      "'https://generativelanguage.googleapis.com/v1beta/models?pageSize=200'",
      // Waar een illustratie getekend wordt, als de gebruiker daar een token
      // voor heeft ingevuld. Twee diensten om uit te kiezen, dus twee
      // adressen - en het tweede draagt het account van de gebruiker in zich.
      "'https://router.huggingface.co/nscale/v1/images/generations'",
      "'https://api.cloudflare.com/client/v4/accounts/\$accountId/ai/run/'",
      // Een product opzoeken bij Open Food Facts, als de gebruiker dat bij
      // Voeding aanzette (DECISIONS 320): op barcode, en op naam.
      "'https://world.openfoodfacts.org/api/v3/product/'",
      "'https://world.openfoodfacts.org/cgi/search.pl'",
    });

    // And every one of them is a host this app is allowed to know.
    for (final url in urls.map((m) => m.group(0)!)) {
      expect(
        url.contains('api.anthropic.com') ||
            url.contains('generativelanguage.googleapis.com') ||
            url.contains('router.huggingface.co') ||
            url.contains('api.cloudflare.com') ||
            url.contains('world.openfoodfacts.org'),
        isTrue,
        reason: url,
      );
    }
  });

  test('nothing else in the app names either host', () {
    for (final (path, source) in sources()) {
      if (path == client) continue;
      for (final host in [
        'api.anthropic.com',
        'googleapis.com',
        'huggingface.co',
        'api.cloudflare.com',
        'openfoodfacts.org',
      ]) {
        expect(source, isNot(contains(host)), reason: path);
      }
    }
  });

  test('the key is never written to a log', () {
    // print and debugPrint are the two ways something ends up in logcat, and
    // the file that holds the key is the file that must not use either.
    final source = read(client);
    expect(source, isNot(contains('debugPrint')));
    expect(source, isNot(RegExp(r'(^|\s)print\(')));
  });

  test(
    'the build-time tools are the only other thing that fetches anything',
    () {
      // They run on a computer, never in the app, and the README says so.
      final seed = File('tool/build_exercise_seed.dart').readAsStringSync();
      expect(seed, contains('HttpClient'));
    },
  );
}
