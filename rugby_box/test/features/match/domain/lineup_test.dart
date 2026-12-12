import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/features/match/domain/lineup.dart';

void main() {
  group('positionName', () {
    test('nomme les postes des titulaires en français', () {
      expect(positionName(1), 'Pilier gauche');
      expect(positionName(2), 'Talonneur');
      expect(positionName(3), 'Pilier droit');
      expect(positionName(4), '2e ligne');
      expect(positionName(5), '2e ligne');
      expect(positionName(6), '3e ligne aile');
      expect(positionName(7), '3e ligne aile');
      expect(positionName(8), '3e ligne centre');
      expect(positionName(9), 'Demi de mêlée');
      expect(positionName(10), 'Demi d’ouverture');
      expect(positionName(11), 'Ailier');
      expect(positionName(12), 'Centre');
      expect(positionName(13), 'Centre');
      expect(positionName(14), 'Ailier');
      expect(positionName(15), 'Arrière');
    });

    test('au-delà de 15 : remplaçant', () {
      expect(positionName(16), 'Remplaçant');
      expect(positionName(23), 'Remplaçant');
    });
  });

  test('les titulaires portent les numéros 1 à 15', () {
    expect(lastStarterNumber, 15);
    expect(positionName(lastStarterNumber), 'Arrière');
    expect(positionName(lastStarterNumber + 1), 'Remplaçant');
  });

  group('TeamLineup', () {
    const starter = LineupPlayer(
      number: 15,
      name: 'Marius Domon',
      lastName: 'Domon',
    );
    const bench = LineupPlayer(number: 16, name: 'Lohann Gil', lastName: 'Gil');

    test('le joueur au numéro donné, ou null', () {
      const lineup = TeamLineup(starters: [starter], replacements: [bench]);

      expect(lineup.player(15), starter);
      expect(lineup.player(16), bench);
      expect(lineup.player(9), isNull);
    });
  });
}
