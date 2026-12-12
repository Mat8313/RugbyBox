import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/team/domain/team_matches.dart';

Team _team(String id) => Team(id: id, name: id, shortName: id);

Match _match(
  String id,
  String home,
  String away, {
  MatchStatus status = MatchStatus.planned,
  int day = 13,
}) => Match(
  id: id,
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 12, day, 14),
  status: status,
  homeTeam: _team(home),
  awayTeam: _team(away),
  homeScore: status.hasScore ? 10 : null,
  awayScore: status.hasScore ? 7 : null,
);

void main() {
  group('teamNextMatches', () {
    test(
      'ses matchs pas encore finis, aujourd’hui puis les jours suivants',
      () {
        final today = [
          _match('1', 'a', 'b', status: MatchStatus.finished, day: 12),
          _match('2', 'c', 'x', status: MatchStatus.inProgress, day: 12),
          _match('3', 'd', 'e', day: 12),
        ];
        final upcoming = [
          _match('4', 'x', 'f', day: 15),
          _match('5', 'g', 'h', day: 16),
          _match('6', 'i', 'x', day: 20),
        ];

        expect(
          [for (final m in teamNextMatches(today, upcoming, 'x')) m.id],
          ['2', '4', '6'],
        );
      },
    );

    test('ni reporté ni annulé', () {
      final upcoming = [
        _match('1', 'x', 'a', status: MatchStatus.postponed),
        _match('2', 'b', 'x', status: MatchStatus.canceled),
        _match('3', 'x', 'c'),
      ];

      expect(
        [for (final m in teamNextMatches(const [], upcoming, 'x')) m.id],
        ['3'],
      );
    });
  });

  group('teamFormMatch', () {
    test('son match du jour, même fini, d’abord', () {
      final today = [
        _match('1', 'x', 'a', status: MatchStatus.finished, day: 12),
      ];
      final upcoming = [_match('2', 'x', 'b', day: 15)];

      expect(teamFormMatch(today, upcoming, 'x')?.id, '1');
    });

    test('sinon son prochain match', () {
      final upcoming = [
        _match('1', 'a', 'b', day: 14),
        _match('2', 'c', 'x', day: 15),
        _match('3', 'x', 'd', day: 20),
      ];

      expect(teamFormMatch(const [], upcoming, 'x')?.id, '2');
    });

    test('aucun match en vue : rien', () {
      expect(teamFormMatch(const [], [_match('1', 'a', 'b')], 'x'), isNull);
    });
  });
}
