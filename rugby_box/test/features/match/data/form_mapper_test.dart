import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/features/match/data/form_mapper.dart';
import 'package:rugby_box/features/match/domain/match_form.dart';

EspnSummaryDto _load(String fileName) => EspnSummaryDto.fromJson(
  jsonDecode(File('test/fixtures/espn/$fileName').readAsStringSync())
      as Map<String, dynamic>,
);

/// Un résumé : Toulon (`901`) reçoit Pau (`902`).
EspnSummaryDto _summary({
  List<Map<String, Object?>> lastFive = const [],
  List<Map<String, Object?>> headToHead = const [],
}) => EspnSummaryDto.fromJson({
  'header': {
    'competitions': [
      {
        'competitors': [
          {
            'homeAway': 'home',
            'team': {'id': '901', 'displayName': 'Toulon'},
          },
          {
            'homeAway': 'away',
            'team': {'id': '902', 'displayName': 'Pau'},
          },
        ],
      },
    ],
  },
  'lastFiveGames': lastFive,
  'headToHeadGames': headToHead,
});

Map<String, Object?> _games(String teamId, List<Map<String, Object?>> events) =>
    {
      'team': {'id': teamId},
      'events': events,
    };

/// Un match passé : [home] reçoit [away].
Map<String, Object?> _past({
  String? date = '2026-12-05T15:05Z',
  String? home = '901',
  String? away = '9',
  String? homeScore = '20',
  String? awayScore = '6',
  String? opponent = 'Bordeaux Begles',
  String? opponentId = '9',
  String? link = 'https://www.espn.com/rugby/match/_/gameId/1/league/270559',
}) => {
  'gameDate': date,
  'homeTeamId': home,
  'awayTeamId': away,
  'homeTeamScore': homeScore,
  'awayTeamScore': awayScore,
  'opponent': {'id': opponentId, 'displayName': opponent},
  'links': [
    if (link != null) {'href': link},
  ],
};

void main() {
  group('mapEspnForm sur un vrai match', () {
    final form = mapEspnForm(
      _load('summary_leicester_clermont_2026-12-12.json'),
    );

    test('la forme de chaque équipe, du plus récent au plus ancien', () {
      expect(form.home, hasLength(5));
      expect(form.away, hasLength(5));
      expect(
        form.home.first,
        PastGame(
          kickoffUtc: DateTime.utc(2026, 12, 5, 15, 5),
          opponent: form.home.first.opponent,
          atHome: false,
          score: 32,
          opponentScore: 28,
          competition: 'PREMIERSHIP',
        ),
      );
      expect(form.home.first.opponent.name, 'Harlequins');
      expect(form.home.map((g) => g.result), [
        GameResult.win,
        GameResult.win,
        GameResult.win,
        GameResult.loss,
        GameResult.win,
      ]);
    });

    test('un club connu garde son nom français', () {
      // Clermont a battu Toulon 40-14 le 29/11.
      expect(form.away[1].opponent.name, 'RC Toulon');
      expect(form.away[1].opponent.shortName, 'RCT');
    });

    test('les face-à-face, vus par l’équipe qui reçoit', () {
      expect(form.headToHead, hasLength(5));
      final last = form.headToHead.first;
      expect(last.kickoffUtc, DateTime.utc(2023, 1, 13, 20));
      expect(last.atHome, isFalse);
      expect(last.score, 44);
      expect(last.opponentScore, 29);
      expect(last.opponent.id, '25917');
      expect(last.competition, 'CHAMPIONS CUP');
    });

    test('pas de face-à-face : liste vide', () {
      expect(
        mapEspnForm(_load('summary_604322_avant-match.json')).headToHead,
        isEmpty,
      );
    });
  });

  group('mapEspnForm, cas limites', () {
    test('chaque équipe à sa place, quel que soit l’ordre d’ESPN', () {
      final form = mapEspnForm(
        _summary(
          lastFive: [
            _games('902', [_past(home: '902', homeScore: '3', awayScore: '0')]),
            _games('901', [_past()]),
          ],
        ),
      );

      expect(form.home.single.score, 20);
      expect(form.away.single.score, 3);
    });

    test('à l’extérieur : les scores sont inversés', () {
      final game = mapEspnForm(
        _summary(
          lastFive: [
            _games('901', [
              _past(home: '9', away: '901', homeScore: '25', awayScore: '24'),
            ]),
          ],
        ),
      ).home.single;

      expect(game.atHome, isFalse);
      expect(game.score, 24);
      expect(game.opponentScore, 25);
      expect(game.result, GameResult.loss);
    });

    test('face-à-face vu par l’équipe qui se déplace : remis à l’endroit', () {
      final game = mapEspnForm(
        _summary(
          headToHead: [
            _games('902', [
              _past(
                home: '902',
                away: '901',
                homeScore: '30',
                awayScore: '10',
                opponent: 'Toulon',
                opponentId: '901',
              ),
            ]),
          ],
        ),
      ).headToHead.single;

      // Vu par Toulon : défaite 10-30 à Pau.
      expect(game.atHome, isFalse);
      expect(game.score, 10);
      expect(game.opponentScore, 30);
      expect(game.opponent.id, '902');
      expect(game.opponent.name, 'Pau');
    });

    test('face-à-face donnés deux fois : une seule liste, sans doublon', () {
      final headToHead = mapEspnForm(
        _summary(
          headToHead: [
            _games('901', [_past(away: '902', opponentId: '902')]),
            _games('902', [_past(away: '902', opponentId: '901')]),
          ],
        ),
      ).headToHead;

      expect(headToHead, hasLength(1));
    });

    test('compétition hors catalogue ou sans lien : pas de nom', () {
      final games = mapEspnForm(
        _summary(
          lastFive: [
            _games('901', [
              _past(
                link: 'https://www.espn.com/rugby/match/_/gameId/1/league/999',
              ),
              _past(link: null),
              _past(link: 'https://www.espn.com/rugby/match/_/gameId/1'),
            ]),
          ],
        ),
      ).home;

      expect(games.map((g) => g.competition), [null, null, null]);
    });

    test('oublie un match illisible', () {
      expect(
        mapEspnForm(
          _summary(
            lastFive: [
              _games('901', [
                _past(date: null),
                _past(date: 'hier'),
                _past(home: '7', away: '8'),
                _past(homeScore: null),
                _past(awayScore: 'x'),
                _past(opponentId: null),
              ]),
            ],
          ),
        ).home,
        isEmpty,
      );
    });

    test('une équipe inconnue du match est ignorée', () {
      final form = mapEspnForm(
        _summary(
          lastFive: [
            _games('5', [_past(home: '5')]),
          ],
          headToHead: [
            _games('5', [_past(home: '5')]),
          ],
        ),
      );

      expect(form.isEmpty, isTrue);
    });

    test('sans en-tête : forme vide', () {
      expect(mapEspnForm(EspnSummaryDto.fromJson({})).isEmpty, isTrue);
    });
  });
}
