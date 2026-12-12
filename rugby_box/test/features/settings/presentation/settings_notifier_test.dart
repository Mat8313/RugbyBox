import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/network/wifi_forget.dart';
import 'package:rugby_box/core/storage/json_store.dart';
import 'package:rugby_box/core/storage/storage_providers.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_providers.dart';
import 'package:rugby_box/features/settings/domain/carousel_settings.dart';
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

  test(
    'le nom du fichier ne change jamais : les box déjà réglées le relisent',
    () {
      expect(settingsDocument, 'reglages');
    },
  );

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

    test(
      'au premier démarrage : réglages par défaut, parcours à faire',
      () async {
        expect(
          await loadSettings(MemoryJsonStore()),
          const Settings(setupDone: false),
        );
      },
    );
  });

  group('SettingsNotifier', () {
    test('part des réglages lus au démarrage', () {
      expect(container.read(settingsProvider).favoriteTeamId, '25922');
    });

    test('termine le parcours et l’enregistre, choix compris', () async {
      final first = ProviderContainer.test(
        overrides: [
          jsonStoreProvider.overrideWithValue(store),
          initialSettingsProvider.overrideWithValue(
            const Settings(setupDone: false),
          ),
        ],
      );
      final notifier = first.read(settingsProvider.notifier);
      await notifier.setFavoriteTeam('25922');
      // Coupure ici : le parcours reprendra au prochain démarrage.
      expect((await loadSettings(store)).setupDone, isFalse);

      await notifier.completeSetup();

      expect(first.read(settingsProvider).setupDone, isTrue);
      expect(
        await loadSettings(store),
        const Settings(favoriteTeamId: '25922'),
      );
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

    test('change la page gardée en direct et l’enregistre', () async {
      await container.read(settingsProvider.notifier).setLiveLock(LiveLock.off);

      expect(
        await loadSettings(store),
        const Settings(favoriteTeamId: '25922', liveLock: LiveLock.off),
      );
    });

    test('change le carrousel et l’enregistre', () async {
      const carousel = CarouselSettings(intervalSeconds: 0, home: 'matches');
      await container.read(settingsProvider.notifier).setCarousel(carousel);

      expect(
        await loadSettings(store),
        const Settings(favoriteTeamId: '25922', carousel: carousel),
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

  group('SettingsNotifier, compétitions', () {
    test('suit puis ne suit plus une compétition, et l’enregistre', () async {
      final notifier = container.read(settingsProvider.notifier);

      await notifier.setCompetitionFollowed('267979', followed: true);
      expect(
        container.read(settingsProvider).followedCompetitionIds,
        contains('267979'),
      );
      await notifier.setCompetitionFollowed('267979', followed: false);

      expect(
        container.read(settingsProvider).followedCompetitionIds,
        isNot(contains('267979')),
      );
      expect(store.writes, 2);
    });

    test('refuse de retirer la dernière compétition', () async {
      final notifier = container.read(settingsProvider.notifier);
      for (final id in defaultFollowedCompetitionIds.skip(1)) {
        await notifier.setCompetitionFollowed(id, followed: false);
      }

      await notifier.setCompetitionFollowed(
        defaultFollowedCompetitionIds.first,
        followed: false,
      );

      expect(container.read(settingsProvider).followedCompetitionIds, {
        defaultFollowedCompetitionIds.first,
      });
    });

    test('followedCompetitionsProvider suit l’ordre du catalogue', () async {
      await container
          .read(settingsProvider.notifier)
          .setCompetitionFollowed('267979', followed: true);

      final followed = container.read(followedCompetitionsProvider);

      expect(followed.first, top14);
      expect(followed.map((c) => c.id), [
        for (final c in allCompetitions)
          if (container
              .read(settingsProvider)
              .followedCompetitionIds
              .contains(c.id))
            c.id,
      ]);
    });
  });

  group('SettingsNotifier.factoryReset', () {
    late _RecordingWifiForget wifi;
    late ProviderContainer reset;

    setUp(() {
      wifi = _RecordingWifiForget(store);
      reset = ProviderContainer.test(
        overrides: [
          jsonStoreProvider.overrideWithValue(store),
          wifiForgetProvider.overrideWithValue(wifi),
          initialSettingsProvider.overrideWithValue(
            const Settings(
              favoriteTeamId: '25922',
              orientation: ScreenOrientation.portrait,
              followedCompetitionIds: {'270559'},
            ),
          ),
        ],
      );
    });

    test('réglages d’origine et parcours à refaire, enregistrés', () async {
      await reset.read(settingsProvider.notifier).factoryReset();

      expect(reset.read(settingsProvider), const Settings(setupDone: false));
      // Relus comme au prochain démarrage : toujours le parcours.
      expect(await loadSettings(store), const Settings(setupDone: false));
    });

    test(
      'oublie le Wi-Fi une fois, après avoir enregistré les réglages',
      () async {
        await reset.read(settingsProvider.notifier).factoryReset();

        expect(wifi.calls, 1);
        expect(wifi.writesBefore, 1);
      },
    );

    test('carte en lecture seule : le Wi-Fi est quand même oublié', () async {
      store.broken = true;

      await reset.read(settingsProvider.notifier).factoryReset();

      expect(reset.read(settingsProvider).setupDone, isFalse);
      expect(wifi.calls, 1);
    });

    test('déjà à zéro : le Wi-Fi est quand même oublié', () async {
      final notifier = reset.read(settingsProvider.notifier);
      await notifier.factoryReset();

      await notifier.factoryReset();

      expect(wifi.calls, 2);
    });
  });
}

/// Compte les oublis, et les écritures du store faites avant chacun.
class _RecordingWifiForget implements WifiForget {
  _RecordingWifiForget(this.store);

  final _CountingStore store;
  int calls = 0;
  int writesBefore = -1;

  @override
  Future<bool> forgetNetworks() async {
    calls++;
    writesBefore = store.writes;
    return true;
  }
}
