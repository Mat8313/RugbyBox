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

      expect(await heartbeat.waitForSignal(), isTrue);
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

      await const TarExtractor().extract(archive, into);

      expect(File('${into.path}/run.sh').readAsStringSync(), '#!/bin/sh');
    });

    test('lève une ProcessException sur une archive abîmée', () async {
      final archive = File('${dir.path}/a.tar.gz')..writeAsStringSync('non');

      await expectLater(
        const TarExtractor().extract(archive, dir),
        throwsA(isA<ProcessException>()),
      );
    });
  });

  group('SystemdApp', () {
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
