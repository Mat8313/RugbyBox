import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/caching_espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/domain/standing_row.dart';
import 'package:rugby_box/core/storage/json_store.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
import 'package:rugby_box/features/standings/presentation/standings_notifier.dart';
import 'package:rugby_box/features/tutorial/data/demo_espn_data_source.dart';

import '../../../support/demo_switch.dart';
import '../../../support/fixture_data_source.dart';

/// Fausse source dont on peut couper le scoreboard en cours de test.
class _SwitchableSource implements EspnDataSource {
  static const _fixtures = FixtureDataSource(
    scoreboardFile: 'scoreboard_top14_2026-09-20.json',
    standingsFile: 'standings_top14_2027.json',
  );

  bool scoreboardDown = false;
  bool standingsDown = false;

  @override
  Future<EspnScoreboardDto> fetchScoreboard(String leagueId, DateTime day) {
    if (scoreboardDown) throw Exception('ESPN injoignable');
    return _fixtures.fetchScoreboard(leagueId, day);
  }

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) {
    if (standingsDown) throw Exception('ESPN injoignable');
    return _fixtures.fetchStandings(leagueId, season);
  }
}

void main() {
  late _SwitchableSource source;
  late ProviderContainer container;

  /// États successifs du classement, notés à partir du premier chargement.
  late List<AsyncValue<List<StandingRow>>> standingsStates;

  setUp(() async {
    source = _SwitchableSource();
    container = ProviderContainer.test(
      overrides: [espnDataSourceProvider.overrideWithValue(source)],
    );
    standingsStates = [];
    container.listen(
      standingsProvider(top14),
      (_, next) => standingsStates.add(next),
    );
    // Les matchs d'abord : sinon leur premier chargement relancerait le
    // classement pendant le test.
    await container.read(matchesProvider.future);
    await container.read(standingsProvider(top14).future);
    standingsStates.clear();
  });

  /// Relance les matchs et attend qu'ils aient fini, puis que le classement
  /// ait réagi.
  Future<void> refreshMatches() async {
    container.invalidate(matchesProvider);
    // Pas de `matchesProvider.future` : en erreur, il attend le réessai, et
    // l'état reste un AsyncLoading qui porte l'erreur (retryMatches).
    bool settled(AsyncValue<Object?> state) =>
        !state.isLoading || state.hasError;
    while (!settled(container.read(matchesProvider))) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await container.read(standingsProvider(top14).future);
  }

  /// Nombre de relectures du classement depuis le premier chargement.
  int standingsReloads() =>
      standingsStates.where((state) => state.isLoading).length;

  group('StandingsNotifier', () {
    test('rend les 14 lignes du classement, triées', () async {
      final rows = await container.read(standingsProvider(top14).future);

      expect(rows.map((row) => row.rank), [for (var i = 1; i <= 14; i++) i]);
    });

    test('se relit quand les matchs ont une nouvelle valeur', () async {
      await refreshMatches();

      // Une seule fois : l'état intermédiaire du rafraîchissement des
      // matchs (AsyncData en chargement) ne compte pas.
      expect(standingsReloads(), 1);
      expect(container.read(standingsProvider(top14)).hasValue, isTrue);
    });

    test('ne bouge pas quand le scoreboard tombe en panne', () async {
      source.scoreboardDown = true;

      await refreshMatches();

      expect(container.read(matchesProvider).hasError, isTrue);
      expect(standingsReloads(), 0);
      expect(container.read(standingsProvider(top14)).value, hasLength(14));
    });
  });

  group('StandingsNotifier, réessai', () {
    test('garde le classement d’une même source pendant un réessai', () async {
      source.standingsDown = true;

      container.invalidate(standingsProvider(top14));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Rien n'a changé de source : le dernier classement reste le bon.
      expect(container.read(standingsProvider(top14)).value, hasLength(14));
    });
  });

  group('StandingsNotifier, fin de la visite', () {
    test('reprend le classement de la carte quand ESPN le rend vide', () async {
      // Vu le 19/12 : ESPN rendait un classement vide, et la page a gardé
      // celui de la visite guidée (Toulon 3e). Le vrai, gardé sur la
      // carte, met Toulon 12e.
      final store = MemoryJsonStore();
      await store.write(
        cachedStandingsName('270559', 2027),
        await readEspnFixture('standings_top14_2027.json'),
      );
      final visit = ProviderContainer.test(
        overrides: [
          espnDataSourceProvider.overrideWithValue(
            CachingEspnDataSource(inner: _EmptyStandingsSource(), store: store),
          ),
          demoSourcesWhileSwitchedOn(
            DemoEspnDataSource(favoriteId: '25986', now: DateTime.now),
          ),
        ],
      );
      visit.listen(standingsProvider(top14), (_, _) {});
      int toulonRank() => visit
          .read(standingsProvider(top14))
          .requireValue
          .firstWhere((row) => row.team.id == '25986')
          .rank;
      await visit.read(standingsProvider(top14).future);
      expect(toulonRank(), 3, reason: 'la démo');

      visit.read(demoSwitchProvider.notifier).end();
      await visit.read(standingsProvider(top14).future);

      expect(toulonRank(), 12);
    });
  });
}

/// ESPN depuis le 16/12 : des matchs, mais un classement sans équipe.
class _EmptyStandingsSource extends _SwitchableSource {
  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) async =>
      const EspnStandingsDto(children: []);
}
