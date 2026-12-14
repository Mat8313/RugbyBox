import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/competition.dart';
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

final _champions = competitionById('271937')!;
final _challenge = competitionById('272073')!;

/// Un match de [competition] entre [home] et l'équipe « x ».
Match _game(
  Competition competition,
  DateTime kickoffUtc, {
  String home = 'h',
}) => Match(
  id: '${_id++}',
  competition: competition,
  kickoffUtc: kickoffUtc,
  status: MatchStatus.planned,
  homeTeam: Team(id: home, name: home, shortName: home),
  awayTeam: const Team(id: 'x', name: 'x', shortName: 'x'),
);

void main() {
  group('nextRounds', () {
    final order = [top14, _champions, _challenge];
    final friday = DateTime.utc(2026, 12, 11, 20);
    final saturday = DateTime.utc(2026, 12, 12, 14);
    final nextSaturday = DateTime.utc(2026, 12, 19, 14);

    List<String> names(NextRounds next) => [
      for (final round in next.rounds) round.competition.id,
    ];

    test('rien à venir : aucune journée', () {
      final next = nextRounds(const [], order, favoriteId: 'fav');

      expect(next.rounds, isEmpty);
      expect(next.start, 0);
    });

    test('une journée par compétition, dans l’ordre des compétitions', () {
      final cup = _game(_champions, friday);
      final league = _game(top14, nextSaturday);

      final next = nextRounds([cup, league], order, favoriteId: 'fav');

      expect(names(next), [top14.id, _champions.id]);
      expect(next.rounds[0].matches, [league]);
      expect(next.rounds[1].matches, [cup]);
    });

    test('chaque compétition a sa propre prochaine journée', () {
      // La journée de Champions Cup ne mange pas celle du Top 14 (et
      // inversement) : sans découpage, le 11/12 en ramenait ~15.
      final cupFriday = _game(_champions, friday);
      final cupSaturday = _game(_champions, saturday);
      final cupLater = _game(_champions, nextSaturday);
      final leagueLater = _game(top14, nextSaturday);

      final next = nextRounds(
        [cupFriday, cupSaturday, cupLater, leagueLater],
        order,
        favoriteId: 'fav',
      );

      expect(next.rounds[0].matches, [leagueLater]);
      expect(next.rounds[1].matches, [cupFriday, cupSaturday]);
    });

    test('commence par la journée du favori', () {
      final next = nextRounds(
        [
          _game(top14, friday),
          _game(_champions, saturday),
          _game(_challenge, nextSaturday, home: 'fav'),
        ],
        order,
        favoriteId: 'fav',
      );

      expect(next.start, 2);
    });

    test('sans le favori : la journée qui commence le plus tôt', () {
      final next = nextRounds(
        [_game(_challenge, friday), _game(top14, saturday)],
        order,
        favoriteId: 'fav',
      );

      expect(names(next), [top14.id, _challenge.id]);
      expect(next.start, 1);
    });

    test('à égalité de date : la première dans l’ordre', () {
      final next = nextRounds(
        [_game(_champions, friday), _game(top14, friday)],
        order,
        favoriteId: 'fav',
      );

      expect(next.start, 0);
    });

    test('le favori dans le premier onglet, même s’il joue plus tard', () {
      final next = nextRounds(
        [_game(top14, nextSaturday, home: 'fav'), _game(_champions, friday)],
        order,
        favoriteId: 'fav',
      );

      expect(next.start, 0);
    });

    test('le favori ne joue qu’un des matchs de sa journée', () {
      final next = nextRounds(
        [
          _game(top14, friday),
          _game(_champions, saturday, home: 'fav'),
          _game(_champions, saturday),
        ],
        order,
        favoriteId: 'fav',
      );

      expect(next.start, 1);
    });

    test('la plus tôt se juge au premier match, pas au dernier', () {
      // Top 14 du vendredi au dimanche, Champions Cup le samedi seulement.
      final next = nextRounds(
        [
          _game(top14, friday),
          _game(top14, DateTime.utc(2026, 12, 13, 15)),
          _game(_champions, saturday),
        ],
        order,
        favoriteId: 'fav',
      );

      expect(next.start, 0);
    });

    test('idem quand la plus tôt est en second', () {
      // Champions Cup du vendredi au dimanche, Top 14 le samedi seulement.
      final next = nextRounds(
        [
          _game(top14, saturday),
          _game(_champions, friday),
          _game(_champions, DateTime.utc(2026, 12, 13, 15)),
        ],
        order,
        favoriteId: 'fav',
      );

      expect(next.start, 1);
    });

    test('le favori à l’extérieur compte aussi', () {
      final away = Match(
        id: 'away',
        competition: _champions,
        kickoffUtc: saturday,
        status: MatchStatus.planned,
        homeTeam: const Team(id: 'h', name: 'h', shortName: 'h'),
        awayTeam: const Team(id: 'fav', name: 'fav', shortName: 'fav'),
      );

      final next = nextRounds(
        [_game(top14, friday), away],
        order,
        favoriteId: 'fav',
      );

      expect(next.start, 1);
    });

    test('une compétition hors de la liste est ignorée', () {
      final next = nextRounds(
        [_game(_challenge, friday)],
        [top14],
        favoriteId: 'fav',
      );

      expect(next.rounds, isEmpty);
    });
  });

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
