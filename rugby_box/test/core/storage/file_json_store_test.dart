import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:rugby_box/core/storage/file_json_store.dart';

void main() {
  late Directory dir;
  late FileJsonStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rugbybox_store_');
    // Deux niveaux de dossiers qui n'existent pas encore : le store doit
    // les créer tous les deux.
    store = FileJsonStore(Directory('${dir.path}/var/etat'));
  });

  tearDown(() => dir.delete(recursive: true));

  group('FileJsonStore', () {
    test('rend null pour un nom jamais écrit', () async {
      expect(await store.read('reglages'), isNull);
    });

    test('relit ce qu’il a écrit', () async {
      await store.write('reglages', {
        'favori': '25986',
        'liste': [1, 2],
      });

      expect(await store.read('reglages'), {
        'favori': '25986',
        'liste': [1, 2],
      });
    });

    test('remplace l’ancien contenu', () async {
      await store.write('reglages', {'v': 1});
      await store.write('reglages', {'v': 2});

      expect(await store.read('reglages'), {'v': 2});
    });

    test('ne laisse aucun fichier temporaire derrière lui', () async {
      await store.write('reglages', {'v': 1});

      final names = Directory('${dir.path}/var/etat')
          .listSync()
          .map((entity) => entity.uri.pathSegments.last)
          .toList();
      expect(names, ['reglages.json']);
    });

    test('deux écritures simultanées du même document réussissent', () async {
      // Vu sur le Pi : deux pages demandent le même classement en même
      // temps, et les deux écritures se disputaient le même .tmp.
      await Future.wait([
        for (var i = 0; i < 5; i++) store.write('classement', {'v': i}),
      ]);

      expect(await store.read('classement'), isA<Map<String, dynamic>>());
      final names = Directory('${dir.path}/var/etat')
          .listSync()
          .map((entity) => entity.uri.pathSegments.last)
          .toList();
      expect(names, ['classement.json']);
    });

    test('la dernière écriture demandée gagne', () async {
      await Future.wait([
        store.write('classement', {'v': 1}),
        store.write('classement', {'v': 2}),
      ]);

      expect(await store.read('classement'), {'v': 2});
    });

    test('une écriture ratée ne bloque pas les suivantes', () async {
      final failed = store.write('classement', Object()); // pas du JSON
      final next = store.write('classement', {'v': 3});

      await expectLater(failed, throwsA(isA<JsonUnsupportedObjectError>()));
      await next;
      expect(await store.read('classement'), {'v': 3});
    });

    test('traite un fichier abîmé comme absent, et le signale', () async {
      await store.write('reglages', {'v': 1});
      File('${dir.path}/var/etat/reglages.json').writeAsStringSync('{"v": 1');
      final records = <LogRecord>[];
      final subscription = Logger.root.onRecord.listen(records.add);
      addTearDown(subscription.cancel);

      expect(await store.read('reglages'), isNull);
      expect(records.single.level, Level.WARNING);
      expect(records.single.loggerName, 'FileJsonStore');
      expect(records.single.message, contains('reglages.json'));
    });

    test('ignore un fichier temporaire laissé par une coupure', () async {
      await store.write('reglages', {'v': 1});
      // Coupure pendant l'écriture suivante : seul le .tmp est à moitié écrit.
      File('${dir.path}/var/etat/reglages.json.tmp')
          .writeAsStringSync('{"v": ');

      expect(await store.read('reglages'), {'v': 1});
    });
  });
}
