import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/time/freshness.dart';

void main() {
  group('ageLabel', () {
    test("moins d'une minute : à l'instant", () {
      expect(ageLabel(Duration.zero), "à l'instant");
      expect(ageLabel(const Duration(seconds: 59)), "à l'instant");
    });

    test("une horloge qui recule donne « à l'instant »", () {
      expect(ageLabel(const Duration(minutes: -5)), "à l'instant");
    });

    test('en minutes sous une heure', () {
      expect(ageLabel(const Duration(minutes: 1)), 'il y a 1 min');
      expect(
        ageLabel(const Duration(minutes: 12, seconds: 50)),
        'il y a 12 min',
      );
      expect(ageLabel(const Duration(minutes: 59)), 'il y a 59 min');
    });

    test('en heures sous un jour', () {
      expect(ageLabel(const Duration(hours: 1)), 'il y a 1 h');
      expect(ageLabel(const Duration(hours: 23, minutes: 59)), 'il y a 23 h');
    });

    test('en jours au-delà', () {
      expect(ageLabel(const Duration(days: 1)), 'il y a 1 j');
      expect(ageLabel(const Duration(days: 3, hours: 20)), 'il y a 3 j');
    });
  });

  group('latestOf', () {
    final early = DateTime.utc(2026, 12, 14, 10);
    final late = DateTime.utc(2026, 12, 14, 11);

    test('rend la plus récente, quel que soit l’ordre', () {
      expect(latestOf([early, late]), late);
      expect(latestOf([late, early]), late);
    });

    test('ignore les absents', () {
      expect(latestOf([null, early, null]), early);
    });

    test('rien de connu : null', () {
      expect(latestOf(const []), isNull);
      expect(latestOf(const [null, null]), isNull);
    });
  });
}
