import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/storage/state_directory.dart';

void main() {
  group('stateDirectoryPath', () {
    test('prend le dossier fourni par systemd (StateDirectory=)', () {
      expect(
        stateDirectoryPath({
          'STATE_DIRECTORY': '/var/lib/rugbybox',
          'HOME': '/home/rugby',
        }),
        '/var/lib/rugbybox',
      );
    });

    test('garde le premier quand systemd en donne plusieurs', () {
      expect(
        stateDirectoryPath({'STATE_DIRECTORY': '/data/rugbybox:/var/lib/x'}),
        '/data/rugbybox',
      );
    });

    test('se rabat sur ~/.rugbybox (Linux, puis Windows)', () {
      expect(
        stateDirectoryPath({'HOME': '/home/rugby'}),
        '/home/rugby/.rugbybox',
      );
      expect(
        stateDirectoryPath({'USERPROFILE': r'C:\Users\matis'}),
        r'C:\Users\matis/.rugbybox',
      );
    });

    test('ignore une variable vide', () {
      expect(
        stateDirectoryPath({'STATE_DIRECTORY': '', 'HOME': '/home/rugby'}),
        '/home/rugby/.rugbybox',
      );
    });

    test('rend null sans aucune piste', () {
      expect(stateDirectoryPath({}), isNull);
    });
  });
}
