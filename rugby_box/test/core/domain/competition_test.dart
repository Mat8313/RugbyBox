import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/domain/competition.dart';

void main() {
  const club = Competition(
    id: '270559',
    name: 'Top 14',
    shortName: 'TOP 14',
    format: CompetitionFormat.league,
  );
  const calendar = Competition(
    id: '164205',
    name: 'Coupe du monde',
    shortName: 'MONDIAL',
    format: CompetitionFormat.pools,
    crossesNewYear: false,
  );

  group('Competition.seasonOf', () {
    test('saison de clubs : d’août à juin, nommée par son année de fin', () {
      expect(club.seasonOf(DateTime.utc(2026, 8, 1)), 2027);
      expect(club.seasonOf(DateTime.utc(2026, 12, 31)), 2027);
      expect(club.seasonOf(DateTime.utc(2027, 1, 1)), 2027);
      expect(club.seasonOf(DateTime.utc(2027, 7, 31)), 2027);
    });

    test('par défaut, une compétition va d’une année sur l’autre', () {
      expect(club.crossesNewYear, isTrue);
    });

    test('compétition d’une année civile : l’année du jour', () {
      // Coupe du monde 2027, en septembre-octobre.
      expect(calendar.seasonOf(DateTime.utc(2027, 9, 20)), 2027);
      expect(calendar.seasonOf(DateTime.utc(2027, 1, 1)), 2027);
      expect(calendar.seasonOf(DateTime.utc(2027, 12, 31)), 2027);
    });
  });

  group('CompetitionFormat', () {
    test('sait si la compétition a un classement', () {
      expect(CompetitionFormat.league.hasTable, isTrue);
      expect(CompetitionFormat.pools.hasTable, isTrue);
      expect(CompetitionFormat.noTable.hasTable, isFalse);
    });
  });
}
