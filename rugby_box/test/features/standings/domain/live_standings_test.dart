import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/domain/standing_row.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/standings/domain/live_standings.dart';

StandingRow _row(
  String id,
  int rank,
  int points, {
  String? group,
  int pointsFor = 100,
  int pointsAgainst = 100,
}) => StandingRow(
  team: Team(id: id, name: 'Équipe $id', shortName: id),
  group: group,
  season: 2027,
  rank: rank,
  won: 5,
  drawn: 0,
  lost: 5,
  pointsFor: pointsFor,
  pointsAgainst: pointsAgainst,
  tryBonus: 1,
  losingBonus: 1,
  points: points,
);

LiveScore _score(
  String home,
  int homeScore,
  String away,
  int awayScore, {
  int? homeTries,
  int? awayTries,
}) => LiveScore(
  homeId: home,
  awayId: away,
  homeScore: homeScore,
  awayScore: awayScore,
  homeTries: homeTries,
  awayTries: awayTries,
);

const _top14 = BonusRule(losingMargin: 5);

LiveStanding _of(List<LiveStanding> table, String id) =>
    table.singleWhere((s) => s.row.team.id == id);

void main() {
  group('bonusRuleOf', () {
    test('Top 14 : défaite de 5 points ou moins', () {
      expect(bonusRuleOf('270559'), const BonusRule(losingMargin: 5));
    });

    test('Champions Cup : défaite de 7 points ou moins', () {
      expect(bonusRuleOf('271937'), const BonusRule(losingMargin: 7));
    });

    test('règle pas vérifiée : pas de classement en direct', () {
      expect(bonusRuleOf('267979'), isNull);
      expect(bonusRuleOf('272073'), isNull);
    });
  });

  group('applyLiveScores, un match', () {
    final table = [_row('A', 1, 40), _row('B', 2, 30)];

    test('victoire : +4, un match joué de plus, points marqués', () {
      final a = _of(
        applyLiveScores(table, [_score('A', 20, 'B', 10)], _top14),
        'A',
      );

      expect(a.row.points, 44);
      expect(a.row.won, 6);
      expect(a.row.drawn, 0);
      expect(a.row.lost, 5);
      expect(a.row.pointsFor, 120);
      expect(a.row.pointsAgainst, 110);
      expect(a.playing, isTrue);
    });

    test('défaite large : rien, une défaite de plus', () {
      final b = _of(
        applyLiveScores(table, [_score('A', 20, 'B', 10)], _top14),
        'B',
      );

      expect(b.row.points, 30);
      expect(b.row.won, 5);
      expect(b.row.drawn, 0);
      expect(b.row.lost, 6);
      expect(b.row.losingBonus, 1);
    });

    test('nul : +2 chacun', () {
      final live = applyLiveScores(table, [_score('A', 13, 'B', 13)], _top14);

      expect(_of(live, 'A').row.points, 42);
      expect(_of(live, 'A').row.drawn, 1);
      expect(_of(live, 'A').row.won, 5);
      expect(_of(live, 'A').row.lost, 5);
      expect(_of(live, 'B').row.points, 32);
      expect(_of(live, 'B').row.drawn, 1);
    });

    test('bonus défensif jusqu’à l’écart de la règle, pas au-delà', () {
      for (final (margin, bonus) in [(5, 1), (6, 0), (1, 1)]) {
        final b = _of(
          applyLiveScores(table, [_score('A', 20 + margin, 'B', 20)], _top14),
          'B',
        );
        expect(b.row.points, 30 + bonus, reason: 'écart $margin');
        expect(b.row.losingBonus, 1 + bonus, reason: 'écart $margin');
      }
      final b = _of(
        applyLiveScores(table, [
          _score('A', 27, 'B', 20),
        ], const BonusRule(losingMargin: 7)),
        'B',
      );
      expect(b.row.points, 31);
    });

    test('bonus offensif : victoire avec 3 essais de plus', () {
      final a = _of(
        applyLiveScores(table, [
          _score('A', 31, 'B', 10, homeTries: 5, awayTries: 2),
        ], _top14),
        'A',
      );

      expect(a.row.points, 45);
      expect(a.row.tryBonus, 2);
    });

    test('2 essais de plus seulement : pas de bonus', () {
      final a = _of(
        applyLiveScores(table, [
          _score('A', 31, 'B', 10, homeTries: 4, awayTries: 2),
        ], _top14),
        'A',
      );

      expect(a.row.points, 44);
    });

    test('3 essais de plus mais battu : pas de bonus offensif', () {
      final b = _of(
        applyLiveScores(table, [
          _score('A', 40, 'B', 15, homeTries: 0, awayTries: 3),
        ], _top14),
        'B',
      );

      expect(b.row.points, 30);
      expect(b.row.tryBonus, 1);
    });

    test('l’équipe qui se déplace peut prendre le bonus offensif', () {
      final b = _of(
        applyLiveScores(table, [
          _score('A', 3, 'B', 35, homeTries: 0, awayTries: 5),
        ], _top14),
        'B',
      );

      expect(b.row.points, 35);
    });

    test('essais inconnus : pas de bonus offensif', () {
      final a = _of(
        applyLiveScores(table, [_score('A', 50, 'B', 0, homeTries: 7)], _top14),
        'A',
      );

      expect(a.row.points, 44);
    });

    test('une équipe qui ne joue pas ne bouge pas', () {
      final live = applyLiveScores(
        [...table, _row('C', 3, 20)],
        [_score('A', 20, 'B', 10)],
        _top14,
      );

      expect(_of(live, 'C').row, _row('C', 3, 20));
      expect(_of(live, 'C').playing, isFalse);
    });

    test('un camp absent du classement : l’autre compte quand même', () {
      final live = applyLiveScores(table, [_score('A', 20, 'Z', 10)], _top14);

      expect(_of(live, 'A').row.points, 44);
      expect(live, hasLength(2));
    });
  });

  group('applyLiveScores, rangs', () {
    test('reclasse par points et garde l’ancien rang', () {
      final live = applyLiveScores(
        [_row('A', 1, 40), _row('B', 2, 38), _row('C', 3, 37)],
        [_score('C', 30, 'A', 10)],
        _top14,
      );

      expect(live.map((s) => s.row.team.id), ['C', 'A', 'B']);
      expect(live.map((s) => s.row.rank), [1, 2, 3]);
      expect(live.map((s) => s.previousRank), [3, 1, 2]);
      expect(_of(live, 'C').rankChange, 2);
      expect(_of(live, 'A').rankChange, -1);
      expect(_of(live, 'B').rankChange, -1);
    });

    test('à égalité de points : la meilleure différence d’abord', () {
      final live = applyLiveScores(
        [
          _row('A', 1, 40, pointsFor: 200, pointsAgainst: 100),
          _row('B', 2, 36, pointsFor: 300, pointsAgainst: 100),
          _row('C', 3, 30),
        ],
        // B gagne de 20 : 40 points pour A et B, B a la meilleure
        // différence.
        [_score('B', 30, 'C', 10)],
        _top14,
      );

      expect(live.map((s) => s.row.team.id), ['B', 'A', 'C']);
    });

    test('à égalité de tout : l’ordre officiel', () {
      final live = applyLiveScores(
        [
          _row('A', 1, 40),
          _row('B', 2, 40),
          _row('C', 3, 30),
          _row('D', 4, 30),
        ],
        [_score('C', 10, 'D', 10)],
        _top14,
      );

      expect(live.map((s) => s.row.team.id), ['A', 'B', 'C', 'D']);
    });

    test('chaque poule garde ses rangs, dans l’ordre des poules', () {
      final live = applyLiveScores(
        [
          _row('A', 1, 10, group: 'Poule 1'),
          _row('B', 2, 5, group: 'Poule 1'),
          _row('C', 1, 9, group: 'Poule 2'),
          _row('D', 2, 8, group: 'Poule 2'),
        ],
        [_score('D', 20, 'B', 10)],
        _top14,
      );

      expect(live.map((s) => s.row.team.id), ['A', 'B', 'D', 'C']);
      expect(live.map((s) => s.row.rank), [1, 2, 1, 2]);
    });
  });
}
