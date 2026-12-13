import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/celebration/domain/score_event.dart';

const _toulon = Team(id: '25921', name: 'RC Toulon', shortName: 'RCT');
const _vannes = Team(id: '289337', name: 'RC Vannes', shortName: 'VAN');

Match _match(int? home, int? away, {MatchStatus? status}) => Match(
  id: '604385',
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 9, 26, 14, 30),
  status: status ?? MatchStatus.inProgress,
  homeTeam: _toulon,
  awayTeam: _vannes,
  homeScore: home,
  awayScore: away,
);

void main() {
  group('scoreKindOf', () {
    test('devine le genre de points à l’écart', () {
      expect(scoreKindOf(5), ScoreKind.tryScored);
      expect(scoreKindOf(7), ScoreKind.convertedTry);
      expect(scoreKindOf(2), ScoreKind.conversion);
      expect(scoreKindOf(3), ScoreKind.penalty);
      expect(scoreKindOf(10), ScoreKind.points);
      expect(scoreKindOf(1), ScoreKind.points);
    });
  });

  group('scoreEvents', () {
    test('un essai de l’équipe qui reçoit', () {
      expect(scoreEvents(_match(7, 10), _match(12, 10)), [
        const ScoreEvent(
          team: _toulon,
          home: true,
          kind: ScoreKind.tryScored,
          points: 5,
          homeBefore: 7,
          awayBefore: 10,
          homeAfter: 12,
          awayAfter: 10,
        ),
      ]);
    });

    test('un essai transformé de l’équipe qui se déplace', () {
      expect(scoreEvents(_match(7, 10), _match(7, 17)), [
        const ScoreEvent(
          team: _vannes,
          home: false,
          kind: ScoreKind.convertedTry,
          points: 7,
          homeBefore: 7,
          awayBefore: 10,
          homeAfter: 7,
          awayAfter: 17,
        ),
      ]);
    });

    test('les deux marquent : deux animations, la seconde part de la '
        'première', () {
      expect(scoreEvents(_match(7, 10), _match(14, 13)), [
        const ScoreEvent(
          team: _toulon,
          home: true,
          kind: ScoreKind.convertedTry,
          points: 7,
          homeBefore: 7,
          awayBefore: 10,
          homeAfter: 14,
          awayAfter: 10,
        ),
        const ScoreEvent(
          team: _vannes,
          home: false,
          kind: ScoreKind.penalty,
          points: 3,
          homeBefore: 14,
          awayBefore: 10,
          homeAfter: 14,
          awayAfter: 13,
        ),
      ]);
    });

    test('rien ne bouge : rien', () {
      expect(scoreEvents(_match(7, 10), _match(7, 10)), isEmpty);
    });

    test('un score qui recule (correction d’ESPN) : rien', () {
      // Vu le 26/09 : 5-7 puis 0-10 à 17 h 15.
      expect(scoreEvents(_match(5, 7), _match(0, 7)), isEmpty);
    });

    test('un recul d’un côté n’empêche pas l’autre de marquer', () {
      expect(scoreEvents(_match(5, 7), _match(0, 10)), [
        const ScoreEvent(
          team: _vannes,
          home: false,
          kind: ScoreKind.penalty,
          points: 3,
          homeBefore: 0,
          awayBefore: 7,
          homeAfter: 0,
          awayAfter: 10,
        ),
      ]);
    });

    test('pas encore de score : il compte pour 0', () {
      final before = _match(null, null, status: MatchStatus.planned);
      expect(scoreEvents(before, _match(3, 0)), [
        const ScoreEvent(
          team: _toulon,
          home: true,
          kind: ScoreKind.penalty,
          points: 3,
          homeBefore: 0,
          awayBefore: 0,
          homeAfter: 3,
          awayAfter: 0,
        ),
      ]);
    });

    test('pas encore commencé, deux relevés de suite : rien', () {
      // Avant le coup d'envoi, la page se rafraîchit aussi : un score
      // absent des deux côtés ne doit rien jouer.
      final planned = _match(null, null, status: MatchStatus.planned);
      expect(scoreEvents(planned, planned), isEmpty);
    });

    test('un écart inhabituel garde ses points', () {
      expect(
        scoreEvents(_match(0, 0), _match(10, 0)).single.kind,
        ScoreKind.points,
      );
      expect(scoreEvents(_match(0, 0), _match(10, 0)).single.points, 10);
    });
  });
}
