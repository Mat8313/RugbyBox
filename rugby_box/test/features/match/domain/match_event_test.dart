import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/features/match/domain/match_event.dart';

void main() {
  test('les points de chaque événement', () {
    expect(MatchEventKind.tryScored.points, 5);
    expect(MatchEventKind.conversion.points, 2);
    expect(MatchEventKind.penaltyGoal.points, 3);
    expect(MatchEventKind.dropGoal.points, 3);
    expect(MatchEventKind.penaltyTry.points, 7);
    expect(MatchEventKind.yellowCard.points, 0);
    expect(MatchEventKind.redCard.points, 0);
  });

  test('compte les essais de chaque équipe, essais de pénalité compris', () {
    MatchEvent event(MatchEventKind kind, {required bool home}) => MatchEvent(
      kind: kind,
      clock: "10'",
      home: home,
      player: null,
      homeScore: 0,
      awayScore: 0,
    );

    final events = [
      event(MatchEventKind.tryScored, home: true),
      event(MatchEventKind.conversion, home: true),
      event(MatchEventKind.penaltyTry, home: true),
      event(MatchEventKind.tryScored, home: false),
      event(MatchEventKind.yellowCard, home: false),
      event(MatchEventKind.penaltyGoal, home: false),
      event(MatchEventKind.dropGoal, home: true),
    ];

    expect(events.tries, (home: 2, away: 1));
    expect(const <MatchEvent>[].tries, (home: 0, away: 0));
  });
}
