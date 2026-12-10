import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/time/clock_sync.dart';

import '../../support/fixture_data_source.dart';

void main() {
  group('rugbyRepositoryProvider', () {
    ProviderContainer newContainer() => ProviderContainer.test(
      overrides: [
        espnDataSourceProvider.overrideWithValue(
          const FixtureDataSource(
            scoreboardFile: 'scoreboard_top14_2026-09-20.json',
            standingsFile: 'standings_top14_2027.json',
          ),
        ),
        clockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 10)),
      ],
    );

    test('une instance par compétition, qui garde donc son cache', () {
      final container = newContainer();
      final champions = competitionById('271937')!;

      final first = container.read(rugbyRepositoryProvider(top14));
      final second = container.read(rugbyRepositoryProvider(top14));
      final other = container.read(rugbyRepositoryProvider(champions));

      expect(identical(first, second), isTrue);
      expect(first.competition, top14);
      expect(other.competition, champions);
      expect(identical(first, other), isFalse);
    });

    test('prend l’horloge de l’app', () {
      final repository = newContainer().read(rugbyRepositoryProvider(top14));

      expect(repository.now(), DateTime.utc(2026, 12, 10));
    });

    test('échoue clairement si la source n’a pas été fournie', () {
      final container = ProviderContainer.test();

      expect(
        () => container.read(rugbyRepositoryProvider(top14)),
        throwsA(anything),
      );
    });
  });
}
