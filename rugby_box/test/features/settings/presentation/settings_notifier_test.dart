import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:rugby_box/core/storage/json_store.dart';
import 'package:rugby_box/core/storage/storage_providers.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_providers.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';

/// Store qui compte les écritures, et peut tomber en panne.
class _CountingStore extends MemoryJsonStore {
  int writes = 0;
  bool broken = false;

  @override
  Future<void> write(String name, Object? json) async {
    if (broken) throw Exception('carte SD en lecture seule');
    writes++;
    await super.write(name, json);
  }
}

void main() {
  late _CountingStore store;
  late ProviderContainer container;

  setUp(() {
    store = _CountingStore();
    container = ProviderContainer.test(
      overrides: [
        jsonStoreProvider.overrideWithValue(store),
        initialSettingsProvider.overrideWithValue(
          const Settings(favoriteTeamId: '25922'),
        ),
      ],
    );
  });

  group('loadSettings', () {
    test('relit les réglages enregistrés', () async {
      await store.write(settingsDocument, {
        'favoriteTeamId': '25922',
        'orientation': 'portrait',
      });

      expect(
        await loadSettings(store),
        const Settings(
          favoriteTeamId: '25922',
          orientation: ScreenOrientation.portrait,
        ),
      );
    });

    test('rend les réglages par défaut au premier démarrage', () async {
      expect(await loadSettings(MemoryJsonStore()), const Settings());
    });
  });

  group('SettingsNotifier', () {
    test('part des réglages lus au démarrage', () {
      expect(container.read(settingsProvider).favoriteTeamId, '25922');
    });

    test('change le favori et l’enregistre', () async {
      await container.read(settingsProvider.notifier).setFavoriteTeam('25986');

      expect(container.read(settingsProvider).favoriteTeamId, '25986');
      expect(await loadSettings(store), const Settings());
    });

    test('change l’orientation et l’enregistre', () async {
      await container
          .read(settingsProvider.notifier)
          .setOrientation(ScreenOrientation.portrait);

      expect(
        await loadSettings(store),
        const Settings(
          favoriteTeamId: '25922',
          orientation: ScreenOrientation.portrait,
        ),
      );
    });

    test('n’écrit pas sur la carte quand rien ne change', () async {
      await container.read(settingsProvider.notifier).setFavoriteTeam('25922');

      expect(store.writes, 0);
    });

    test(
      'garde le changement même si l’écriture échoue, et le signale',
      () async {
        store.broken = true;
        final records = <LogRecord>[];
        final subscription = Logger.root.onRecord.listen(records.add);
        addTearDown(subscription.cancel);

        await container
            .read(settingsProvider.notifier)
            .setFavoriteTeam('25986');

        expect(container.read(settingsProvider).favoriteTeamId, '25986');
        expect(records.single.level, Level.WARNING);
      },
    );

    test('le favori de l’app suit les réglages', () async {
      expect(container.read(favoriteTeamIdProvider), '25922');

      await container.read(settingsProvider.notifier).setFavoriteTeam('25986');

      expect(container.read(favoriteTeamIdProvider), '25986');
    });
  });
}
