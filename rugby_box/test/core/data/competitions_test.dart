import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/competition.dart';

void main() {
  group('allCompetitions', () {
    test('commence par le Top 14', () {
      expect(allCompetitions.first, top14);
      expect(top14.id, '270559');
    });

    test('a des ids ESPN uniques', () {
      final ids = allCompetitions.map((c) => c.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('connaît les coupes d’Europe et les sélections', () {
      expect(competitionById('271937')?.format, CompetitionFormat.pools);
      expect(competitionById('272073')?.format, CompetitionFormat.pools);
      expect(competitionById('180659')?.format, CompetitionFormat.league);
      expect(competitionById('289234')?.format, CompetitionFormat.noTable);
    });

    test('les compétitions d’été et d’automne suivent l’année civile', () {
      for (final id in ['164205', '17567', '289234', '242041']) {
        expect(competitionById(id)?.crossesNewYear, isFalse, reason: id);
      }
      for (final id in ['270559', '271937', '272073', '267979', '270557']) {
        expect(competitionById(id)?.crossesNewYear, isTrue, reason: id);
      }
    });

    test('chaque compétition a un nom et un nom court', () {
      for (final competition in allCompetitions) {
        expect(competition.name, isNotEmpty, reason: competition.id);
        expect(competition.shortName, isNotEmpty, reason: competition.id);
      }
    });

    test('rend null pour un id inconnu', () {
      expect(competitionById('999'), isNull);
    });
  });

  group('defaultFollowedCompetitionIds', () {
    test('suit le Top 14, les coupes d’Europe et le XV de France', () {
      expect(defaultFollowedCompetitionIds, {
        '270559',
        '271937',
        '272073',
        '180659',
        '17567',
        '164205',
      });
    });

    test('ne contient que des compétitions du catalogue', () {
      for (final id in defaultFollowedCompetitionIds) {
        expect(competitionById(id), isNotNull, reason: id);
      }
    });
  });
}
