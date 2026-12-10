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

  group('visibleStandingRows', () {
    test('un classement unique est montré en entier', () {
      final rows = [_row('a'), _row('b')];

      expect(visibleStandingRows(rows, 'b'), rows);
    });

    test('des poules : celle du favori', () {
      final rows = [
        _row('a', group: 'Poule 1'),
        _row('fav', group: 'Poule 2'),
        _row('c', group: 'Poule 2', rank: 2),
      ];

      expect(visibleStandingRows(rows, 'fav').map((r) => r.team.id), [
        'fav',
        'c',
      ]);
    });

    test('sans le favori : la poule de la France', () {
      final rows = [
        _row('a', group: 'Poule A'),
        _row(franceTeamId, group: 'Poule B'),
      ];

      expect(visibleStandingRows(rows, 'fav').single.team.id, franceTeamId);
    });

    test('ni l’un ni l’autre : la première poule', () {
      final rows = [_row('a', group: 'Poule 1'), _row('b', group: 'Poule 2')];

      expect(visibleStandingRows(rows, 'fav').single.team.id, 'a');
    });

    test('rien à montrer sans ligne', () {
      expect(visibleStandingRows(const [], 'fav'), isEmpty);
    });
  });
}
