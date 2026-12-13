import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/carousel_pages.dart';
import 'package:rugby_box/app/live_lock.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/standing_row.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/live/presentation/live_page.dart';
import 'package:rugby_box/features/multiplex/presentation/multiplex_page.dart';
import 'package:rugby_box/features/settings/domain/carousel_settings.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';
import 'package:rugby_box/features/standings/presentation/standings_notifier.dart';

final _cup = competitionById('271937')!;

final _live = Match(
  id: '1',
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 12, 12, 14),
  status: MatchStatus.inProgress,
  homeTeam: const Team(id: 'a', name: 'A', shortName: 'A'),
  awayTeam: const Team(id: 'b', name: 'B', shortName: 'B'),
);

StandingRow _row(String id, String? group) => StandingRow(
  team: Team(id: id, name: id, shortName: id),
  group: group,
  season: 2027,
  rank: 1,
  won: 0,
  drawn: 0,
  lost: 0,
  pointsFor: 0,
  pointsAgainst: 0,
  tryBonus: 0,
  losingBonus: 0,
  points: 0,
);

class _FixedStandings extends StandingsNotifier {
  _FixedStandings(super.competition, this._rows);

  final List<StandingRow> _rows;

  @override
  Future<List<StandingRow>> build() async => _rows;
}

ProviderContainer _container({
  List<Match> multiplex = const [],
  List<Match> live = const [],
  CarouselSettings carousel = const CarouselSettings(),
}) => ProviderContainer.test(
  overrides: [
    multiplexProvider.overrideWithValue(multiplex),
    soloLiveProvider.overrideWithValue(live),
    livePagesProvider.overrideWithValue((
      multiplex: multiplex.isNotEmpty,
      live: live.isNotEmpty,
    )),
    standingsCompetitionsProvider.overrideWithValue([top14, _cup]),
    initialSettingsProvider.overrideWithValue(Settings(carousel: carousel)),
  ],
);

void main() {
  group('lockedPageIndex', () {
    const pages = ['matches', 'favorite', 'multiplex', 'standings:1'];

    test('la place de la page gardée', () {
      expect(lockedPageIndex(HomePage.favorite, pages), 1);
      expect(lockedPageIndex(HomePage.multiplex, pages), 2);
      expect(lockedPageIndex(HomePage.matches, pages), 0);
    });

    test('rien à garder : null', () {
      expect(lockedPageIndex(null, pages), isNull);
    });

    test('Multiplex masqué : la Journée à la place', () {
      expect(lockedPageIndex(HomePage.multiplex, ['favorite', 'matches']), 1);
    });

    test('le Direct, ou la Journée s’il est masqué', () {
      expect(
        lockedPageIndex(HomePage.live, ['favorite', 'live', 'matches']),
        1,
      );
      expect(lockedPageIndex(HomePage.live, ['favorite', 'matches']), 1);
      expect(lockedPageIndex(HomePage.live, ['favorite']), isNull);
    });

    test('page masquée : rien de gardé', () {
      expect(lockedPageIndex(HomePage.favorite, ['matches']), isNull);
      expect(lockedPageIndex(HomePage.multiplex, ['favorite']), isNull);
    });
  });

  group('carouselPagesProvider', () {
    test(
      'par défaut : favori, Journée, puis un classement par compétition',
      () {
        expect(_container().read(carouselPagesProvider), [
          'favorite',
          'matches',
          'standings:270559',
          'standings:271937',
        ]);
      },
    );

    test('le Multiplex seulement pendant un créneau en direct', () {
      expect(_container(multiplex: [_live]).read(carouselPagesProvider), [
        'favorite',
        'multiplex',
        'matches',
        'standings:270559',
        'standings:271937',
      ]);
    });

    test('le Direct seulement pour un match en direct sans autre page', () {
      expect(_container(live: [_live]).read(carouselPagesProvider), [
        'favorite',
        'live',
        'matches',
        'standings:270559',
        'standings:271937',
      ]);
      expect(
        _container(
          multiplex: [_live],
          live: [_live],
        ).read(carouselPagesProvider).take(4),
        ['favorite', 'multiplex', 'live', 'matches'],
      );
    });

    test('suit les réglages : ordre et pages masquées', () {
      final container = _container(
        carousel: const CarouselSettings(
          order: ['standings:271937', 'favorite'],
          hidden: {'matches'},
        ),
      );

      expect(container.read(carouselPagesProvider), [
        'standings:271937',
        'favorite',
        'standings:270559',
      ]);
    });
  });

  group('allCarouselPagesProvider', () {
    test('toutes les pages possibles : Multiplex et compétitions suivies', () {
      final container = ProviderContainer.test(
        overrides: [
          initialSettingsProvider.overrideWithValue(
            // Le test du XV de France n'a pas de classement.
            const Settings(
              followedCompetitionIds: {'271937', '270559', '289234'},
            ),
          ),
        ],
      );

      expect(container.read(allCarouselPagesProvider), [
        'favorite',
        'multiplex',
        'live',
        'matches',
        'standings:270559',
        'standings:271937',
      ]);
    });
  });

  group('carouselSlotsProvider', () {
    test('une page de poules reste un créneau par poule', () async {
      final container = ProviderContainer.test(
        overrides: [
          multiplexProvider.overrideWithValue(const []),
          soloLiveProvider.overrideWithValue(const []),
          standingsCompetitionsProvider.overrideWithValue([top14, _cup]),
          standingsProvider(top14)
              .overrideWith(() => _FixedStandings(top14, [_row('x', null)])),
          standingsProvider(_cup).overrideWith(
            () => _FixedStandings(_cup, [
              _row('a', 'Poule 1'),
              _row('b', 'Poule 2'),
              _row('c', 'Poule 3'),
              _row('d', 'Poule 4'),
            ]),
          ),
        ],
      );
      container.listen(carouselSlotsProvider, (_, _) {});
      await container.read(standingsProvider(top14).future);
      await container.read(standingsProvider(_cup).future);

      expect(container.read(carouselSlotsProvider), [1, 1, 1, 4]);
    });

    test('classement pas encore là : un créneau', () {
      final container = ProviderContainer.test(
        overrides: [
          multiplexProvider.overrideWithValue(const []),
          soloLiveProvider.overrideWithValue(const []),
          standingsCompetitionsProvider.overrideWithValue([_cup]),
          standingsProvider(_cup)
              .overrideWith(() => _FixedStandings(_cup, const [])),
        ],
      );

      expect(container.read(carouselSlotsProvider), [1, 1, 1]);
    });

    test('le Direct reste un créneau par match', () {
      final other = _live.copyWith(id: '2');
      final container = ProviderContainer.test(
        overrides: [
          multiplexProvider.overrideWithValue(const []),
          livePagesProvider.overrideWithValue((multiplex: false, live: true)),
          soloLiveProvider.overrideWithValue([
            _live,
            other,
            _live.copyWith(id: '3'),
          ]),
          standingsCompetitionsProvider.overrideWithValue(const []),
        ],
      );

      expect(container.read(carouselPagesProvider), [
        'favorite',
        'live',
        'matches',
      ]);
      expect(container.read(carouselSlotsProvider), [1, 3, 1]);
    });
  });
}
