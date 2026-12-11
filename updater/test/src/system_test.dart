import 'dart:io';

import 'package:rugbybox_updater/src/system.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('rugbybox_sys');
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  group('FileHeartbeat', () {
    test('clear efface le signal, même absent', () async {
      final file = File('${dir.path}/heartbeat')..writeAsStringSync('');
      final heartbeat = FileHeartbeat(file);

      await heartbeat.clear();
      await heartbeat.clear();

      expect(file.existsSync(), isFalse);
    });

    test('vrai dès que l’app réécrit le signal', () async {
      final file = File('${dir.path}/heartbeat');
      final heartbeat = FileHeartbeat(
        file,
        timeout: const Duration(seconds: 5),
        pollEvery: const Duration(milliseconds: 20),
      );
      Future<void>.delayed(
        const Duration(milliseconds: 100),
        () => file.writeAsStringSync('ok'),
      );

      final watch = Stopwatch()..start();

      expect(await heartbeat.waitForSignal(), isTrue);
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });

    test('attend 90 s, en regardant toutes les 2 s', () {
      final heartbeat = FileHeartbeat(File('${dir.path}/heartbeat'));

      expect(heartbeat.timeout, const Duration(seconds: 90));
      expect(heartbeat.pollEvery, const Duration(seconds: 2));
    });

    test('faux si rien ne vient avant le délai', () async {
      final heartbeat = FileHeartbeat(
        File('${dir.path}/heartbeat'),
        timeout: const Duration(milliseconds: 150),
        pollEvery: const Duration(milliseconds: 20),
      );
      final watch = Stopwatch()..start();

      expect(await heartbeat.waitForSignal(), isFalse);
      expect(
        watch.elapsed,
        greaterThanOrEqualTo(const Duration(milliseconds: 150)),
      );
    });
  });

  group('TarExtractor', () {
    test('déballe une archive .tar.gz dans le dossier', () async {
      final source = Directory('${dir.path}/src')..createSync();
      File('${source.path}/run.sh').writeAsStringSync('#!/bin/sh');
      final archive = File('${dir.path}/a.tar.gz');
      final made = await Process.run('tar', [
        '-czf',
        archive.path,
        '-C',
        source.path,
        '.',
      ]);
      expect(made.exitCode, 0, reason: '${made.stderr}');
      final into = Directory('${dir.path}/out')..createSync();

      // Le vrai tar ; chown est vérifié à part (pas de propriétaires Unix
      // sous Windows).
      await TarExtractor(
        run: (executable, arguments) => executable == 'chown'
            ? Future.value(ProcessResult(0, 0, '', ''))
            : Process.run(executable, arguments),
      ).extract(archive, into);

      expect(File('${into.path}/run.sh').readAsStringSync(), '#!/bin/sh');
    });

    test('donne la version au propriétaire du dossier des versions', () async {
      final calls = <List<String>>[];
      final into = Directory('${dir.path}/releases/.tmp-v2');

      await TarExtractor(
        run: (executable, arguments) async {
          calls.add([executable, ...arguments]);
          return ProcessResult(0, 0, '', '');
        },
      ).extract(File('a.tar.gz'), into);

      expect(calls, [
        ['tar', '-xzf', 'a.tar.gz', '-C', into.path],
        ['chown', '-R', '--reference=${dir.path}/releases', into.path],
      ]);
    });

    test('lève une ProcessException si chown échoue', () async {
      await expectLater(
        TarExtractor(
          run: (executable, _) async => executable == 'chown'
              ? ProcessResult(0, 1, '', 'interdit')
              : ProcessResult(0, 0, '', ''),
        ).extract(File('a.tar.gz'), Directory('${dir.path}/r/x')),
        throwsA(
          isA<ProcessException>()
              .having((e) => e.executable, 'executable', 'chown')
              .having((e) => e.message, 'message', 'interdit')
              .having((e) => e.errorCode, 'errorCode', 1),
        ),
      );
    });

    test('lève une ProcessException sur une archive abîmée', () async {
      final archive = File('${dir.path}/a.tar.gz')..writeAsStringSync('non');

      await expectLater(
        const TarExtractor().extract(archive, dir),
        throwsA(
          isA<ProcessException>()
              .having((e) => e.executable, 'executable', 'tar')
              .having((e) => e.arguments, 'arguments', ['-xzf', archive.path])
              .having((e) => e.message, 'message', isNotEmpty)
              .having((e) => e.errorCode, 'errorCode', isNot(0)),
        ),
      );
    });
  });

  group('SystemdApp', () {
    test('ne dit rien quand tout va bien', () async {
      final logs = <String>[];
      final app = SystemdApp(
        run: (_, _) async => ProcessResult(0, 0, '', ''),
        log: logs.add,
      );

      await app.restart();

      expect(logs, isEmpty);
    });

    test('sans systemctl : noté, sans lever', () async {
      final logs = <String>[];
      final app = SystemdApp(
        run: (_, _) async => throw const ProcessException('systemctl', []),
        log: logs.add,
      );

      await app.restart();

      expect(logs.single, startsWith('systemctl introuvable : '));
    });

    test('relance le service, et ne lève jamais', () async {
      final calls = <List<String>>[];
      final logs = <String>[];
      final app = SystemdApp(
        run: (executable, arguments) async {
          calls.add([executable, ...arguments]);
          return ProcessResult(0, 1, '', 'refusé');
        },
        log: logs.add,
      );

      await app.restart();

      expect(calls, [
        ['systemctl', 'restart', 'rugbybox.service'],
      ]);
      expect(logs.single, contains('refusé'));
    });
  });
}
