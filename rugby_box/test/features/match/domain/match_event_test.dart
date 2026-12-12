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
}
