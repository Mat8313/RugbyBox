import 'package:rugbybox_updater/src/config.dart';
import 'package:rugbybox_updater/src/updater.dart';
import 'package:test/test.dart';

void main() {
  group('UpdaterConfig.fromEnvironment', () {
    test('valeurs du Pi par défaut', () {
      final config = UpdaterConfig.fromEnvironment({});

      expect(config.repository, 'Mat8313/RugbyBox');
      expect(config.installRoot, '/opt/rugbybox');
      expect(config.heartbeatFile, '/var/lib/rugbybox/heartbeat.json');
      expect(
        config.badTagsFile,
        '/var/lib/rugbybox-updater/mauvaises_versions.txt',
      );
    });

    test('suit le dossier d’état de systemd et les variables fournies', () {
      final config = UpdaterConfig.fromEnvironment({
        'STATE_DIRECTORY': '/var/lib/maj',
        'RUGBYBOX_REPOSITORY': 'moi/fork',
        'RUGBYBOX_ROOT': '/tmp/box',
        'RUGBYBOX_HEARTBEAT': '/tmp/hb',
      });

      expect(config.repository, 'moi/fork');
      expect(config.installRoot, '/tmp/box');
      expect(config.heartbeatFile, '/tmp/hb');
      expect(config.badTagsFile, '/var/lib/maj/mauvaises_versions.txt');
    });

    test('ignore une variable vide', () {
      final config = UpdaterConfig.fromEnvironment({
        'RUGBYBOX_REPOSITORY': '',
        'STATE_DIRECTORY': '',
      });

      expect(config.repository, 'Mat8313/RugbyBox');
      expect(config.badTagsFile, startsWith('/var/lib/rugbybox-updater/'));
    });
  });

  group('exitCodeFor', () {
    test('0 quand tout va bien, 1 quand il faut regarder les journaux', () {
      expect(exitCodeFor(UpdateOutcome.upToDate), 0);
      expect(exitCodeFor(UpdateOutcome.installed), 0);
      expect(exitCodeFor(UpdateOutcome.skippedBad), 0);
      expect(exitCodeFor(UpdateOutcome.skippedManual), 0);
      expect(exitCodeFor(UpdateOutcome.rolledBack), 1);
      expect(exitCodeFor(UpdateOutcome.installedWithoutSignal), 1);
      expect(exitCodeFor(UpdateOutcome.failed), 1);
    });
  });
}
