import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/fixtures/domain/next_round.dart';

int _id = 0;

Match _match(DateTime kickoffUtc, {MatchStatus status = MatchStatus.planned}) =>
    Match(
      id: '${_id++}',
      competition: top14,
      kickoffUtc: kickoffUtc,
      status: status,
      homeTeam: const Team(id: '1', name: 'A', shortName: 'A'),
      awayTeam: const Team(id: '2', name: 'B', shortName: 'B'),
    );

void main() {
  group('nextRound', () {
    test('rend une liste vide sans match à venir', () {
      expect(nextRound([]), isEmpty);
    });

    test('garde une journée étalée du vendredi au dimanche', () {
      final friday = _match(DateTime.utc(2026, 12, 11, 20));
      final saturday = _match(DateTime.utc(2026, 12, 12, 14));
      final sunday = _match(DateTime.utc(2026, 12, 13, 20));

      expect(nextRound([friday, saturday, sunday]), [friday, saturday, sunday]);
    });

    test('s’arrête avant la journée suivante', () {
      final saturday = _match(DateTime.utc(2026, 12, 12, 14));
      final sunday = _match(DateTime.utc(2026, 12, 13, 20));
      // Le samedi suivant : une autre journée.
      final nextSaturday = _match(DateTime.utc(2026, 12, 19, 14));

      expect(nextRound([saturday, sunday, nextSaturday]), [saturday, sunday]);
    });

    test(
      'compte en jours de Paris : un dimanche soir reste dans la journée',
      () {
        final friday = _match(DateTime.utc(2026, 12, 11, 8));
        // Dimanche 23 h 30 à Paris = 22 h 30 UTC : deux jours après vendredi.
        final sundayNight = _match(DateTime.utc(2026, 12, 13, 22, 30));
        // Lundi 0 h 30 à Paris = dimanche 23 h 30 UTC : trois jours après.
        final mondayEarly = _match(DateTime.utc(2026, 12, 13, 23, 30));

        expect(nextRound([friday, sundayNight, mondayEarly]), [
          friday,
          sundayNight,
        ]);
      },
    );

    test('ignore les matchs reportés ou annulés pour choisir le premier', () {
      final postponed = _match(
        DateTime.utc(2026, 12, 11, 20),
        status: MatchStatus.postponed,
      );
      final nextWeek = _match(DateTime.utc(2026, 12, 18, 20));

      expect(nextRound([postponed, nextWeek]), [nextWeek]);
    });

    test('trie par coup d’envoi', () {
      final late = _match(DateTime.utc(2026, 12, 12, 20));
      final early = _match(DateTime.utc(2026, 12, 12, 14));

      expect(nextRound([late, early]), [early, late]);
    });
  });
}
