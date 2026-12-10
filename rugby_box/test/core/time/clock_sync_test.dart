import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/time/clock_sync.dart';

void main() {
  group('isSystemdClockSynced', () {
    test('sans systemd-timesyncd, fait confiance à l’horloge (PC)', () {
      expect(isSystemdClockSynced(exists: (_) => false), isTrue);
    });

    test('avec timesyncd, attend son fichier « synchronized »', () {
      expect(
        isSystemdClockSynced(exists: (path) => path == timesyncDirectory),
        isFalse,
      );
    });

    test('avec timesyncd synchronisé, l’horloge est à l’heure', () {
      expect(isSystemdClockSynced(exists: (_) => true), isTrue);
    });

    test('regarde les chemins de systemd', () {
      final asked = <String>[];
      isSystemdClockSynced(
        exists: (path) {
          asked.add(path);
          return true;
        },
      );

      expect(asked, contains('/run/systemd/timesync'));
      expect(
        isSystemdClockSynced(
          exists: (path) =>
              path == '/run/systemd/timesync' ||
              path == '/run/systemd/timesync/synchronized',
        ),
        isTrue,
      );
    });
  });

  test('sans bootstrap (tests, web), l’horloge est supposée à l’heure', () {
    final container = ProviderContainer.test();

    expect(container.read(clockSyncCheckProvider)(), isTrue);
  });
}
