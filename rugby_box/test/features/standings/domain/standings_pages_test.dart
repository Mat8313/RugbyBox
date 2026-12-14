import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/competition.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/standing_row.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/standings/domain/standings_pages.dart';

final _champions = competitionById('271937')!;
final _sixNations = competitionById('180659')!;
final _tests = competitionById('289234')!;

Match _match(Competition competition) => Match(
  id: competition.id,
  competition: competition,
  kickoffUtc: DateTime.utc(2026, 12, 12),
  status: MatchStatus.planned,
  homeTeam: const Team(id: 'h', name: 'H', shortName: 'H'),
  awayTeam: const Team(id: 'a', name: 'A', shortName: 'A'),
);

StandingRow _row(String teamId, {String? group, int rank = 1}) => StandingRow(
  team: Team(id: teamId, name: teamId, shortName: teamId),
  group: group,
  season: 2027,
  rank: rank,
  won: 0,
  drawn: 0,
  lost: 0,
  pointsFor: 0,
  pointsAgainst: 0,
  tryBonus: 0,
  losingBonus: 0,
  points: 0,
);

void main() {
  group('standingsCompetitions', () {
    test('le Top 14 suivi a toujours sa page', () {
      expect(standingsCompetitions([top14, _champions], const []), [top14]);
    });

    test('une autre compétition seulement si elle a des matchs proches', () {
      expect(
        standingsCompetitions(
          [top14, _champions, _sixNations],
          [_match(_sixNations), _match(_champions)],
        ),
        [top14, _champions, _sixNations],
      );
    });

    test('jamais une compétition sans classement, ni une non suivie', () {
      expect(
        standingsCompetitions([_tests], [_match(_tests), _match(_champions)]),
        isEmpty,
      );
    });
  });

  group('standingPools', () {
    List<List<String>> ids(List<List<StandingRow>> groups) => [
      for (final group in groups) [for (final row in group) row.team.id],
    ];

    test('un classement unique : un seul groupe, en entier', () {
      final rows = [_row('a'), _row('b')];

      final pools = standingPools(rows, 'b');

      expect(pools.groups, [rows]);
      expect(pools.start, 0);
    });

    test('des poules : dans leur ordre, en commençant par celle du favori', () {
      final rows = [
        _row('a', group: 'Poule 1'),
        _row('b', group: 'Poule 2'),
        _row('fav', group: 'Poule 3'),
        _row('c', group: 'Poule 3', rank: 2),
        _row('d', group: 'Poule 4'),
      ];

      final pools = standingPools(rows, 'fav');

      expect(ids(pools.groups), [
        ['a'],
        ['b'],
        ['fav', 'c'],
        ['d'],
      ]);
      expect(pools.start, 2);
    });

    test('sans le favori : la poule de la France d’abord', () {
      // '9' : l'id ESPN du XV de France.
      final rows = [_row('a', group: 'Poule A'), _row('9', group: 'Poule B')];

      expect(standingPools(rows, 'fav').start, 1);
    });

    test('le favori passe avant la France', () {
      final rows = [_row('9', group: 'Poule A'), _row('fav', group: 'Poule B')];

      expect(standingPools(rows, 'fav').start, 1);
    });

    test('ni l’un ni l’autre : la première poule', () {
      final rows = [
        _row('a', group: 'Poule 1'),
        _row('b', group: 'Poule 2'),
        _row('c', group: 'Poule 1', rank: 2),
      ];

      final pools = standingPools(rows, 'fav');

      expect(ids(pools.groups), [
        ['a', 'c'],
        ['b'],
      ]);
      expect(pools.start, 0);
    });

    test('chaque poule une seule fois, même avec plusieurs équipes', () {
      final pools = standingPools([
        _row('a', group: 'Poule 1'),
        _row('b', group: 'Poule 1'),
        _row('c', group: 'Poule 2'),
        _row('d', group: 'Poule 2'),
      ], 'x');

      expect(ids(pools.groups), [
        ['a', 'b'],
        ['c', 'd'],
      ]);
    });

    test('rien à montrer sans ligne', () {
      final pools = standingPools(const [], 'fav');

      expect(pools.groups, isEmpty);
      expect(pools.start, 0);
    });
  });

  group('standingNeighbors', () {
    List<StandingRow> table(int size, {String? group}) => [
      for (var rank = 1; rank <= size; rank++)
        _row('t$rank', group: group, rank: rank),
    ];

    List<String> ids(List<StandingRow> rows) => [
      for (final row in rows) row.team.id,
    ];

    test('deux au-dessus, deux en dessous', () {
      expect(ids(standingNeighbors(table(14), 't7')), [
        't5',
        't6',
        't7',
        't8',
        't9',
      ]);
    });

    test('en tête ou en bas : toujours cinq lignes', () {
      expect(ids(standingNeighbors(table(14), 't1')), [
        't1',
        't2',
        't3',
        't4',
        't5',
      ]);
      expect(ids(standingNeighbors(table(14), 't14')), [
        't10',
        't11',
        't12',
        't13',
        't14',
      ]);
      expect(ids(standingNeighbors(table(14), 't2')).first, 't1');
    });

    test('dans sa poule seulement', () {
      final rows = [
        ...table(3, group: 'Poule 1'),
        for (final row in table(6, group: 'Poule 2'))
          row.copyWith(team: row.team.copyWith(id: 'p2-${row.team.id}')),
      ];

      expect(ids(standingNeighbors(rows, 't2')), ['t1', 't2', 't3']);
      expect(ids(standingNeighbors(rows, 'p2-t6')), [
        'p2-t2',
        'p2-t3',
        'p2-t4',
        'p2-t5',
        'p2-t6',
      ]);
    });

    test('une équipe absente : rien', () {
      expect(standingNeighbors(table(14), 'inconnue'), isEmpty);
    });
  });
}
