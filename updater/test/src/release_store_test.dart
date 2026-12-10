import 'dart:io';

import 'package:rugbybox_updater/src/release_store.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;
  late ReleaseStore store;

  setUp(() {
    root = Directory.systemTemp.createTempSync('rugbybox_store');
    addTearDown(() => root.deleteSync(recursive: true));
    store = ReleaseStore(root);
  });

  /// Une version installée « à la main », avec son run.sh.
  void release(String tag) {
    Directory('${root.path}/releases/$tag').createSync(recursive: true);
    File('${root.path}/releases/$tag/run.sh').writeAsStringSync(tag);
  }

  group('ReleaseStore', () {
    test('sans lien current : aucune version active', () {
      expect(store.currentTag(), isNull);
    });

    test('switchTo fait pointer current vers la version', () async {
      release('v1');
      release('v2');

      await store.switchTo('v1');
      expect(store.currentTag(), 'v1');
      await store.switchTo('v2');

      expect(store.currentTag(), 'v2');
      expect(File('${root.path}/current/run.sh').readAsStringSync(), 'v2');
      expect(Link('${root.path}/current.new').existsSync(), isFalse);
    });

    test('switchTo refuse une version absente, sans rien toucher', () async {
      release('v1');
      await store.switchTo('v1');

      await expectLater(
        store.switchTo('v9'),
        throwsA(
          isA<StateError>().having((e) => e.message, 'message', contains('v9')),
        ),
      );
      expect(store.currentTag(), 'v1');
    });

    test(
      'switchTo passe outre un current.new laissé par une coupure',
      () async {
        release('v1');
        release('v2');
        Link('${root.path}/current.new').createSync('${root.path}/releases/v1');

        await store.switchTo('v2');

        expect(store.currentTag(), 'v2');
      },
    );

    test('lit un lien current posé à la main, avec / final', () {
      release('v1');
      Link('${root.path}/current').createSync('${root.path}/releases/v1/');

      expect(store.currentTag(), 'v1');
    });

    test('has dit si la version est installée', () {
      release('v1');

      expect(store.has('v1'), isTrue);
      expect(store.has('v2'), isFalse);
    });

    test('prune ne garde que les versions demandées', () async {
      for (final tag in ['20261210-200000-abc', 'v1', 'v2', 'v3']) {
        release(tag);
      }
      Directory('${root.path}/releases/.tmp-v4').createSync();

      await store.prune(keep: {'v2', 'v3'});

      final left = Directory('${root.path}/releases')
          .listSync()
          .map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last)
          .toSet();
      expect(left, {'v2', 'v3'});
    });

    test('prune sans dossier des versions ne fait rien', () async {
      await store.prune(keep: {'v1'});

      expect(Directory('${root.path}/releases').existsSync(), isFalse);
    });

    test('adopt range un dossier préparé sous le nom de la version', () {
      final staged = store.stagingDir('v5')..createSync(recursive: true);
      File('${staged.path}/run.sh').writeAsStringSync('v5');

      store.adopt('v5');

      expect(store.has('v5'), isTrue);
      expect(staged.existsSync(), isFalse);
    });

    test('adopt remplace une copie restée d’un essai raté', () {
      release('v5');
      File('${root.path}/releases/v5/vieux').writeAsStringSync('x');
      final staged = store.stagingDir('v5')..createSync(recursive: true);
      File('${staged.path}/run.sh').writeAsStringSync('neuf');

      store.adopt('v5');

      expect(File('${root.path}/releases/v5/vieux').existsSync(), isFalse);
      expect(
        File('${root.path}/releases/v5/run.sh').readAsStringSync(),
        'neuf',
      );
    });
  });
}
