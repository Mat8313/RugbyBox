import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/live_lock.dart';
import 'package:rugby_box/app/screen_power.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_providers.dart';
import 'package:rugby_box/features/live/presentation/live_page.dart';
import 'package:rugby_box/features/multiplex/presentation/multiplex_page.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';

Match _match(MatchStatus status) => Match(
  id: '1',
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 12, 12, 20),
  status: status,
  homeTeam: const Team(id: '25986', name: 'RC Toulon', shortName: 'RCT'),
  awayTeam: const Team(id: '2', name: 'Black Lion', shortName: 'BLA'),
);

void main() {
  HomePage? page(
    LiveLock lock, {
    bool anyLive = true,
    bool favoriteLive = false,
    bool hasMultiplex = false,
    bool hasLive = false,
  }) => lockedPage(
    lock,
    anyLive: anyLive,
    favoriteLive: favoriteLive,
    hasMultiplex: hasMultiplex,
    hasLive: hasLive,
  );

  group('lockedPage', () {
    test('rien en direct : le carrousel tourne, quel que soit le réglage', () {
      for (final lock in LiveLock.values) {
        expect(
          page(lock, anyLive: false, favoriteLive: true, hasMultiplex: true),
          isNull,
          reason: '$lock',
        );
      }
    });

    test('réglage « ne pas garder » : le carrousel tourne toujours', () {
      expect(page(LiveLock.off, favoriteLive: true, hasMultiplex: true), null);
      expect(page(LiveLock.off), isNull);
    });

    group('favori d’abord', () {
      test('le favori joue : sa page, même pendant un multiplex', () {
        expect(
          page(LiveLock.favoriteFirst, favoriteLive: true, hasMultiplex: true),
          HomePage.favorite,
        );
        expect(
          page(LiveLock.favoriteFirst, favoriteLive: true),
          HomePage.favorite,
        );
      });

      test('il ne joue pas : le multiplex s’il y en a un', () {
        expect(
          page(LiveLock.favoriteFirst, hasMultiplex: true),
          HomePage.multiplex,
        );
      });

      test('ni favori ni multiplex : les matchs du jour', () {
        expect(page(LiveLock.favoriteFirst), HomePage.matches);
      });

      test('ni favori ni multiplex, un match seul en direct : le Direct', () {
        expect(page(LiveLock.favoriteFirst, hasLive: true), HomePage.live);
      });

      test('le favori joue : sa page, même avec un Direct', () {
        expect(
          page(LiveLock.favoriteFirst, favoriteLive: true, hasLive: true),
          HomePage.favorite,
        );
      });
    });

    group('les matchs', () {
      test('le multiplex, même si le favori joue', () {
        expect(
          page(LiveLock.matches, favoriteLive: true, hasMultiplex: true),
          HomePage.multiplex,
        );
      });

      test('un seul match en direct : les matchs du jour', () {
        expect(page(LiveLock.matches, favoriteLive: true), HomePage.matches);
      });

      test('le multiplex passe avant le Direct', () {
        expect(
          page(LiveLock.matches, hasMultiplex: true, hasLive: true),
          HomePage.multiplex,
        );
        expect(page(LiveLock.matches, hasLive: true), HomePage.live);
      });

      test('réglage « ne pas garder » : même avec un Direct', () {
        expect(page(LiveLock.off, hasLive: true), isNull);
      });
    });
  });

  group('lockedPageProvider', () {
    HomePage? read({
      LiveLock lock = LiveLock.favoriteFirst,
      bool anyLive = true,
      Match? favorite,
      List<Match> multiplex = const [],
      List<Match> live = const [],
    }) {
      final container = ProviderContainer.test(
        overrides: [
          initialSettingsProvider.overrideWithValue(Settings(liveLock: lock)),
          liveMatchProvider.overrideWithValue(anyLive),
          favoriteMatchProvider.overrideWithValue(AsyncData(favorite)),
          multiplexProvider.overrideWithValue(multiplex),
          soloLiveProvider.overrideWithValue(live),
        ],
      );
      return container.read(lockedPageProvider);
    }

    test('le favori en direct : sa page', () {
      expect(read(favorite: _match(MatchStatus.inProgress)), HomePage.favorite);
    });

    test('le favori pas encore en jeu : les autres matchs', () {
      expect(read(favorite: _match(MatchStatus.planned)), HomePage.matches);
      expect(read(), HomePage.matches);
    });

    test('un multiplex en cours : sa page', () {
      expect(
        read(multiplex: [_match(MatchStatus.inProgress)]),
        HomePage.multiplex,
      );
    });

    test('un match seul en direct, sans multiplex : le Direct', () {
      expect(read(live: [_match(MatchStatus.inProgress)]), HomePage.live);
    });

    test('suit le réglage et l’absence de direct', () {
      expect(read(lock: LiveLock.off), isNull);
      expect(read(anyLive: false), isNull);
    });
  });
}
