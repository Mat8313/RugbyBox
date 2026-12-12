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

  group('standingGroups', () {
    List<List<String>> ids(List<List<StandingRow>> groups) => [
      for (final group in groups) [for (final row in group) row.team.id],
    ];

    test('un classement unique : un seul groupe, en entier', () {
      final rows = [_row('a'), _row('b')];

      expect(standingGroups(rows, 'b'), [rows]);
    });

    test(
      'des poules : celle du favori d’abord, puis les autres dans l’ordre',
      () {
        final rows = [
          _row('a', group: 'Poule 1'),
          _row('b', group: 'Poule 2'),
          _row('fav', group: 'Poule 3'),
          _row('c', group: 'Poule 3', rank: 2),
          _row('d', group: 'Poule 4'),
        ];

        expect(ids(standingGroups(rows, 'fav')), [
          ['fav', 'c'],
          ['a'],
          ['b'],
          ['d'],
        ]);
      },
    );

    test('sans le favori : la poule de la France d’abord', () {
      // '9' : l'id ESPN du XV de France.
      final rows = [_row('a', group: 'Poule A'), _row('9', group: 'Poule B')];

      expect(ids(standingGroups(rows, 'fav')), [
        ['9'],
        ['a'],
      ]);
    });

    test('ni l’un ni l’autre : l’ordre des poules', () {
      final rows = [
        _row('a', group: 'Poule 1'),
        _row('b', group: 'Poule 2'),
        _row('c', group: 'Poule 1', rank: 2),
      ];

      expect(ids(standingGroups(rows, 'fav')), [
        ['a', 'c'],
        ['b'],
      ]);
    });

    test('chaque poule une seule fois, même avec plusieurs équipes', () {
      final groups = standingGroups([
        _row('a', group: 'Poule 1'),
        _row('b', group: 'Poule 1'),
        _row('c', group: 'Poule 2'),
        _row('d', group: 'Poule 2'),
      ], 'x');

      expect(groups.map((g) => g.map((r) => r.team.id)), [
        ['a', 'b'],
        ['c', 'd'],
      ]);
    });

    test('rien à montrer sans ligne', () {
      expect(standingGroups(const [], 'fav'), isEmpty);
    });
  });
}
