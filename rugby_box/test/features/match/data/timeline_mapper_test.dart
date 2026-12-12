import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/features/match/data/timeline_mapper.dart';
import 'package:rugby_box/features/match/domain/match_event.dart';

EspnSummaryDto _load(String fileName) => EspnSummaryDto.fromJson(
  jsonDecode(File('test/fixtures/espn/$fileName').readAsStringSync())
      as Map<String, dynamic>,
);

/// Un résumé : Toulon (`1`) reçoit Vannes (`2`), avec ces [details].
EspnSummaryDto _summary(List<Map<String, Object?>> details) =>
    EspnSummaryDto.fromJson({
      'header': {
        'competitions': [
          {
            'competitors': [
              {
                'homeAway': 'home',
                'team': {'id': '1'},
              },
              {
                'homeAway': 'away',
                'team': {'id': '2'},
              },
            ],
            'details': details,
          },
        ],
      },
    });

Map<String, Object?> _detail(
  String text, {
  String? team = '1',
  String? clock = "10'",
  String? player = 'Marius Domon',
  num? home = 5,
  num? away = 0,
}) => {
  'type': {'text': text},
  'clock': {'displayValue': clock},
  'team': {'id': team},
  'participants': [
    if (player != null)
      {
        'athlete': {'displayName': player},
      },
  ],
  'homeScore': home,
  'awayScore': away,
};

void main() {
  group('mapEspnTimeline sur un vrai match', () {
    final events = mapEspnTimeline(
      _load('summary_leicester_clermont_2026-12-12.json'),
    );

    test('garde les points et les cartons, pas les remplacements', () {
      expect(events, hasLength(15));
      expect(
        events.where((e) => e.kind == MatchEventKind.tryScored),
        hasLength(6),
      );
      expect(
        events.where((e) => e.kind == MatchEventKind.yellowCard),
        hasLength(3),
      );
    });

    test('lit le premier essai, dans l’ordre du match', () {
      expect(
        events.first,
        const MatchEvent(
          kind: MatchEventKind.tryScored,
          clock: "8'",
          home: false,
          player: 'Timeo Frier',
          homeScore: 0,
          awayScore: 5,
        ),
      );
      expect(events.last.homeScore, 28);
      expect(events.last.awayScore, 14);
    });
  });

  group('mapEspnTimeline, cas limites', () {
    test('reconnaît chaque type d’événement', () {
      final kinds = {
        'try': MatchEventKind.tryScored,
        'conversion': MatchEventKind.conversion,
        'penalty goal': MatchEventKind.penaltyGoal,
        'drop goal': MatchEventKind.dropGoal,
        'penalty try': MatchEventKind.penaltyTry,
        'yellow card': MatchEventKind.yellowCard,
        'red card': MatchEventKind.redCard,
        // Majuscules et espaces : même type.
        ' Penalty Goal ': MatchEventKind.penaltyGoal,
      };
      final events = mapEspnTimeline(
        _summary([for (final text in kinds.keys) _detail(text)]),
      );

      expect(events.map((e) => e.kind), kinds.values);
    });

    test('oublie les remplacements et les types inconnus', () {
      expect(
        mapEspnTimeline(
          _summary([
            _detail('player substituted'),
            _detail('substitute on'),
            _detail('missed conversion'),
          ]),
        ),
        isEmpty,
      );
    });

    test('l’équipe qui reçoit ou l’autre, par son id', () {
      final events = mapEspnTimeline(
        _summary([_detail('try', team: '1'), _detail('try', team: '2')]),
      );

      expect(events.map((e) => e.home), [true, false]);
    });

    test(
      'oublie un événement sans minute, sans équipe connue ou sans score',
      () {
        expect(
          mapEspnTimeline(
            _summary([
              _detail('try', clock: null),
              _detail('try', clock: ''),
              _detail('try', team: null),
              _detail('try', team: '3'),
              _detail('try', home: null),
              _detail('try', away: null),
            ]),
          ),
          isEmpty,
        );
      },
    );

    test('plusieurs joueurs : le premier est l’auteur', () {
      final detail = _detail('try')
        ..['participants'] = [
          {
            'athlete': {'displayName': 'Marius Domon'},
          },
          {
            'athlete': {'displayName': 'Baptiste Serin'},
          },
        ];

      expect(mapEspnTimeline(_summary([detail])).single.player, 'Marius Domon');
    });

    test('un essai de pénalité n’a pas de joueur', () {
      final event = mapEspnTimeline(
        _summary([_detail('penalty try', player: null)]),
      ).single;

      expect(event.player, isNull);
    });

    test('sans en-tête ou sans événement : fil vide', () {
      expect(mapEspnTimeline(EspnSummaryDto.fromJson({})), isEmpty);
      expect(mapEspnTimeline(_summary([])), isEmpty);
    });
  });
}
