import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/features/match/data/summary_teams.dart';

EspnSummaryDto _summary(List<Map<String, Object?>> competitors) =>
    EspnSummaryDto.fromJson({
      'header': {
        'competitions': [
          {'competitors': competitors},
        ],
      },
    });

void main() {
  test('trouve chaque camp par homeAway, quel que soit l’ordre', () {
    final teams = espnSummaryTeams(
      _summary([
        {
          'homeAway': 'away',
          'team': {'id': '2'},
        },
        {
          'homeAway': 'home',
          'team': {'id': '1'},
        },
      ]),
    );

    expect(teams.home?.id, '1');
    expect(teams.away?.id, '2');
  });

  test('sans en-tête ou sans camps : null', () {
    final none = espnSummaryTeams(EspnSummaryDto.fromJson({}));
    expect(none.home, isNull);
    expect(none.away, isNull);

    final empty = espnSummaryTeams(_summary([]));
    expect(empty.home, isNull);
    expect(empty.away, isNull);
  });
}
