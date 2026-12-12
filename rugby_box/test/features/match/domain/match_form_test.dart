import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/match/domain/match_form.dart';

PastGame _game(int score, int opponentScore) => PastGame(
  kickoffUtc: DateTime.utc(2026, 12, 5),
  opponent: const Team(id: '1', name: 'Pau', shortName: 'PAU'),
  atHome: true,
  score: score,
  opponentScore: opponentScore,
  competition: 'TOP 14',
);

void main() {
  test('le résultat se lit dans le score', () {
    expect(_game(20, 6).result, GameResult.win);
    expect(_game(14, 40).result, GameResult.loss);
    expect(_game(17, 17).result, GameResult.draw);
  });

  test('vide quand ESPN n’a ni forme ni face-à-face', () {
    const empty = MatchForm(home: [], away: [], headToHead: []);
    expect(empty.isEmpty, isTrue);
    expect(
      MatchForm(
        home: [_game(1, 0)],
        away: const [],
        headToHead: const [],
      ).isEmpty,
      isFalse,
    );
    expect(
      MatchForm(
        home: const [],
        away: [_game(1, 0)],
        headToHead: const [],
      ).isEmpty,
      isFalse,
    );
    expect(
      MatchForm(
        home: const [],
        away: const [],
        headToHead: [_game(1, 0)],
      ).isEmpty,
      isFalse,
    );
  });
}
