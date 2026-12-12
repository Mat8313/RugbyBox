import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/data/espn/espn_mapper.dart';
import 'package:rugby_box/core/data/espn/espn_team_names.dart';

void main() {
  group('espnTeamNames', () {
    test('Couvre les 14 clubs du classement du Top 14 (saison 2027)', () {
      final standings = EspnStandingsDto.fromJson(
        jsonDecode(
          File('test/fixtures/espn/standings_top14_2027.json')
              .readAsStringSync(),
        ) as Map<String, dynamic>,
      );

      final missing = collectEspnTeamIds(standings)
          .difference(espnTeamNames.keys.toSet());

      expect(missing, isEmpty);
    });

    test('Aucun sigle en doublon', () {
      final shortNames = [
        for (final names in espnTeamNames.values) names.shortName,
      ];

      expect(shortNames.toSet().length, shortNames.length);
    });
  });
  group('espnNationNames', () {
    test('Couvre les six équipes du Tournoi', () {
      // Ids du classement des Six Nations chez ESPN (10/12/2026).
      for (final id in ['1', '2', '3', '4', '9', '20']) {
        expect(espnNationNames, contains(id), reason: id);
      }
      expect(espnNationNames['2'], (name: 'Écosse', shortName: 'ECO'));
    });

    test('Ne croise aucun club', () {
      final both = espnNationNames.keys.toSet().intersection(
        espnTeamNames.keys.toSet(),
      );
      expect(both, isEmpty);
    });
  });

  group('espnForeignClubNames', () {
    test('Couvre les clubs étrangers de la Champions Cup, de la Premiership '
        'et de l’URC (vus chez ESPN le 12/12/2026)', () {
      const ids = [
        // Premiership.
        '25898', '25899', '116227', '25900', '25901', '25903', '25906',
        '25907', '25908', '25909',
        // URC.
        '25927', '25953', '25965', '25923', '25967', '25951', '25952',
        '25924', '25958', '25925', '25968', '25966', '25961', '25962',
        '25926', '167124',
        // Challenge Cup.
        '289460', '25955',
      ];
      expect(espnForeignClubNames.keys, containsAll(ids));
    });

    test('Leinster et Leicester ont chacun leur sigle', () {
      expect(
        espnForeignClubNames['25924']!.shortName,
        isNot(espnForeignClubNames['25903']!.shortName),
      );
    });

    test('Ne croise ni un club du Top 14 ni une sélection', () {
      for (final id in espnForeignClubNames.keys) {
        expect(espnTeamNames.containsKey(id), isFalse, reason: id);
        expect(espnNationNames.containsKey(id), isFalse, reason: id);
      }
    });
  });

  group('espnAllTeamLabels', () {
    test('Réunit clubs et sélections, sans sigle en doublon', () {
      expect(
        espnAllTeamLabels.length,
        espnTeamNames.length +
            espnForeignClubNames.length +
            espnNationNames.length,
      );
      final shortNames = [
        for (final names in espnAllTeamLabels.values) names.shortName,
      ];
      expect(shortNames.toSet().length, shortNames.length);
    });
  });
}
