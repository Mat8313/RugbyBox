import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/stale_data.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/time/clock_sync.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';

import '../support/fixture_data_source.dart';

void main() {
  // Une heure récente : `isClockPlausible` refuse les dates trop anciennes.
  final firstLoad = DateTime.utc(2026, 12, 14, 12);
  late DateTime now;

  ProviderContainer containerWith(_SwitchableDataSource source) {
    now = firstLoad;
    final container = ProviderContainer.test(
      overrides: [
        espnDataSourceProvider.overrideWithValue(source),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    container.listen(matchesProvider, (_, _) {});
    return container;
  }

  Future<void> until(ProviderContainer container, bool Function() ok) async {
    while (!ok()) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test('tout va bien : rien de périmé', () async {
    final source = _SwitchableDataSource();
    final container = containerWith(source);

    await container.read(matchesProvider.future);

    expect(container.read(staleSinceProvider), isNull);
  });

  test('un rechargement échoue : rend l’heure du dernier succès', () async {
    final source = _SwitchableDataSource();
    final container = containerWith(source);
    await container.read(matchesProvider.future);

    now = firstLoad.add(const Duration(minutes: 10));
    source.failing = true;
    container.invalidate(matchesProvider);
    await until(container, () => container.read(matchesProvider).hasError);

    expect(container.read(matchesProvider).hasValue, isTrue);
    expect(container.read(staleSinceProvider), firstLoad);
  });

  test('aucune valeur du tout : la page a déjà son message', () async {
    final source = _SwitchableDataSource()..failing = true;
    final container = containerWith(source);

    await until(container, () => container.read(matchesProvider).hasError);

    expect(container.read(staleSinceProvider), isNull);
  });
}

/// Rend les relevés du 20/09, ou tombe en panne quand [failing] est vrai.
class _SwitchableDataSource implements EspnDataSource {
  static const _fixtures = FixtureDataSource(
    scoreboardFile: 'scoreboard_top14_2026-09-20.json',
    standingsFile: 'standings_top14_2027.json',
  );

  bool failing = false;

  @override
  Future<EspnScoreboardDto> fetchScoreboard(String leagueId, DateTime day) {
    if (failing) throw Exception('ESPN injoignable');
    return _fixtures.fetchScoreboard(leagueId, day);
  }

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) {
    if (failing) throw Exception('ESPN injoignable');
    return _fixtures.fetchStandings(leagueId, season);
  }
}
