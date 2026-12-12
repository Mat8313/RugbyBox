import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/ui/match_labels.dart';

void main() {
  // Jeudi 10/12/2026, 20 h à Paris (19 h UTC, heure d'hiver).
  final nowUtc = DateTime.utc(2026, 12, 10, 19);

  group('shortDateLabel', () {
    test('numéro et mois abrégé, à Paris', () {
      expect(shortDateLabel(DateTime.utc(2026, 12, 6, 20, 5)), '6 déc.');
      expect(shortDateLabel(DateTime.utc(2026, 5, 3, 12)), '3 mai');
      expect(shortDateLabel(DateTime.utc(2026, 6, 1)), '1 juin');
      expect(shortDateLabel(DateTime.utc(2026, 7, 1)), '1 juil.');
    });

    test('tard le soir à Londres, déjà le lendemain à Paris', () {
      expect(shortDateLabel(DateTime.utc(2026, 1, 31, 23, 30)), '1 févr.');
    });

    test('tous les mois', () {
      expect(
        [
          for (var month = 1; month <= 12; month++)
            shortDateLabel(DateTime.utc(2026, month, 15, 12)),
        ],
        [
          '15 janv.',
          '15 févr.',
          '15 mars',
          '15 avr.',
          '15 mai',
          '15 juin',
          '15 juil.',
          '15 août',
          '15 sept.',
          '15 oct.',
          '15 nov.',
          '15 déc.',
        ],
      );
    });
  });

  group('shortDayLabel', () {
    test('jour abrégé et numéro, à Paris', () {
      // Samedi 12/12 à 16 h 35 à Paris.
      expect(shortDayLabel(DateTime.utc(2026, 12, 12, 15, 35)), 'sam. 12');
    });

    test('suit le jour de Paris, pas celui d’UTC', () {
      // 23 h 30 UTC le vendredi 11 = 0 h 30 le samedi 12 à Paris.
      expect(shortDayLabel(DateTime.utc(2026, 12, 11, 23, 30)), 'sam. 12');
    });

    test('connaît les sept jours', () {
      expect(
        [
          for (var day = 14; day <= 20; day++)
            shortDayLabel(DateTime.utc(2026, 12, day, 12)),
        ],
        [
          'lun. 14',
          'mar. 15',
          'mer. 16',
          'jeu. 17',
          'ven. 18',
          'sam. 19',
          'dim. 20',
        ],
      );
    });
  });

  group('longDayLabel', () {
    test('« Aujourd’hui » et « Demain » quand c’est proche', () {
      expect(
        longDayLabel(DateTime.utc(2026, 12, 10, 20), nowUtc),
        'Aujourd’hui',
      );
      expect(longDayLabel(DateTime.utc(2026, 12, 11, 20), nowUtc), 'Demain');
    });

    test('le jour en toutes lettres au-delà', () {
      expect(
        longDayLabel(DateTime.utc(2026, 12, 12, 15, 35), nowUtc),
        'Samedi 12 décembre',
      );
    });

    test('connaît les douze mois', () {
      expect(
        [
          for (var month = 1; month <= 12; month++)
            longDayLabel(
              DateTime.utc(2027, month, 15, 12),
              nowUtc,
            ).split(' ').last,
        ],
        [
          'janvier',
          'février',
          'mars',
          'avril',
          'mai',
          'juin',
          'juillet',
          'août',
          'septembre',
          'octobre',
          'novembre',
          'décembre',
        ],
      );
    });

    test('compte les jours à Paris, autour de minuit', () {
      // 23 h 30 UTC le 10 = 0 h 30 le 11 à Paris : on y est déjà.
      final lateUtc = DateTime.utc(2026, 12, 10, 23, 30);
      expect(
        longDayLabel(DateTime.utc(2026, 12, 11, 20), lateUtc),
        'Aujourd’hui',
      );
    });
  });
}
