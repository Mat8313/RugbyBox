import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/features/match/data/lineup_mapper.dart';
import 'package:rugby_box/features/match/domain/lineup.dart';

EspnSummaryDto _load(String fileName) => EspnSummaryDto.fromJson(
  jsonDecode(File('test/fixtures/espn/$fileName').readAsStringSync())
      as Map<String, dynamic>,
);

Map<String, Object?> _player(
  Object? jersey,
  Object? name, {
  Object? lastName,
}) => {
  'jersey': jersey,
  'athlete': {'displayName': name, 'lastName': lastName},
};

Map<String, Object?> _side(String homeAway, List<Object?> roster) => {
  'homeAway': homeAway,
  'roster': roster,
};

EspnSummaryDto _summary(List<Object?> rosters) =>
    EspnSummaryDto.fromJson({'rosters': rosters});

void main() {
  group('mapEspnLineup sur une vraie feuille', () {
    final lineup = mapEspnLineup(_load('summary_604322_avant-match.json'))!;

    test('15 titulaires dans l’ordre des numéros', () {
      expect(lineup.home.starters.map((p) => p.number), [
        for (var i = 1; i <= 15; i++) i,
      ]);
      expect(lineup.home.player(15)?.name, 'Marius Domon');
      expect(lineup.home.player(8)?.name, 'Mikheili Shioshvili');
    });

    test('8 remplaçants, de 16 à 23', () {
      expect(lineup.home.replacements.map((p) => p.number), [
        for (var i = 16; i <= 23; i++) i,
      ]);
      expect(lineup.home.player(17)?.name, 'Rabah Slimani');
    });

    test('garde le nom de famille donné par ESPN', () {
      expect(lineup.home.player(1)?.lastName, 'Jean-Christophe');
      expect(lineup.home.player(7)?.lastName, 'Quere Karaba');
    });

    test('chaque camp à sa place', () {
      expect(lineup.away.player(15)?.name, 'Otar Metreveli');
    });
  });

  group('mapEspnLineup, cas limites', () {
    test('les camps sont lus par homeAway, pas par leur ordre', () {
      final lineup = mapEspnLineup(
        _summary([
          _side('away', [_player('9', 'Extérieur')]),
          _side('home', [_player('9', 'Domicile')]),
        ]),
      )!;

      expect(lineup.home.player(9)?.name, 'Domicile');
      expect(lineup.away.player(9)?.name, 'Extérieur');
    });

    test('sans nom de famille : tout après le premier espace', () {
      final lineup = mapEspnLineup(
        _summary([
          _side('home', [
            _player('9', 'Hayam El Bibouji'),
            _player('10', 'Ken', lastName: ''),
            _player('11', 'Jean Pierre Martin', lastName: 'Martin'),
          ]),
          _side('away', [_player('9', 'Extérieur')]),
        ]),
      )!;

      expect(lineup.home.player(9)?.lastName, 'El Bibouji');
      expect(lineup.home.player(10)?.lastName, 'Ken');
      expect(lineup.home.player(11)?.lastName, 'Martin');
    });

    test('pas encore de feuille : null', () {
      expect(mapEspnLineup(EspnSummaryDto.fromJson({})), isNull);
      expect(mapEspnLineup(_summary([])), isNull);
    });

    test('un camp sans joueur lisible : null (rien à montrer à moitié)', () {
      expect(
        mapEspnLineup(
          _summary([
            _side('home', [_player('9', 'Domicile')]),
            _side('away', []),
          ]),
        ),
        isNull,
      );
      expect(
        mapEspnLineup(
          _summary([
            _side('home', [_player('9', 'Domicile')]),
          ]),
        ),
        isNull,
      );
    });

    test('oublie les joueurs sans numéro ou sans nom lisible', () {
      final lineup = mapEspnLineup(
        _summary([
          _side('home', [
            _player('9', 'Gardé'),
            _player(null, 'Sans numéro'),
            _player('dix', 'Numéro abîmé'),
            _player('0', 'Numéro zéro'),
            _player('11', null),
            _player('12', ''),
          ]),
          _side('away', [_player('9', 'Extérieur')]),
        ]),
      )!;

      expect(lineup.home.starters.map((p) => p.name), ['Gardé']);
      expect(lineup.home.replacements, isEmpty);
    });

    test('trie les numéros et coupe à 15 / 16', () {
      final lineup = mapEspnLineup(
        _summary([
          _side('home', [
            _player('16', 'Banc'),
            _player('15', 'Arrière'),
            _player('1', 'Pilier'),
          ]),
          _side('away', [_player('9', 'Extérieur')]),
        ]),
      )!;

      expect(lineup.home.starters.map((p) => p.number), [1, 15]);
      expect(lineup.home.replacements.map((p) => p.number), [16]);
    });
  });
}
