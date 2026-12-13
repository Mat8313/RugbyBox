import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/espn/espn_team_names.dart';
import 'package:rugby_box/core/data/rugby_repository.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/time/paris_time.dart';
import 'package:rugby_box/features/live/domain/solo_live_matches.dart';
import 'package:rugby_box/features/match/data/form_mapper.dart';
import 'package:rugby_box/features/match/data/lineup_mapper.dart';
import 'package:rugby_box/features/match/data/timeline_mapper.dart';
import 'package:rugby_box/features/multiplex/domain/multiplex_matches.dart';
import 'package:rugby_box/features/tutorial/data/demo_espn_data_source.dart';

const _toulouse = '25922';

/// Samedi 13 décembre 2026, 16 h 02 à Paris.
final _now = DateTime.utc(2026, 12, 13, 15, 2);

void main() {
  late DemoEspnDataSource demo;
  late RugbyRepository repository;

  setUp(() {
    demo = DemoEspnDataSource(favoriteId: _toulouse, now: () => _now);
    repository = RugbyRepository(
      dataSource: demo,
      competition: top14,
      now: () => _now,
    );
  });

  Future<List<Match>> today() => repository.fetchMatches(parisDay(_now));

  test(
    'la journée : le favori en direct, à domicile, et tout le reste',
    () async {
      final matches = await today();

      final favorite = matches.firstWhere((m) => m.id == demoFavoriteMatchId);
      expect(favorite.homeTeam.id, _toulouse);
      expect(favorite.homeTeam.name, 'Stade Toulousain');
      expect(favorite.status, MatchStatus.inProgress);
      expect((favorite.homeScore, favorite.awayScore), (10, 6));
      expect(
        matches.map((m) => m.status),
        containsAll(MatchStatus.values.take(3)),
      );
      expect(matches, hasLength(6));
    },
  );

  test('juste après minuit, les matchs du jour restent ceux du jour', () async {
    // 0 h 10 à Paris : les coups d'envoi (25 min, 55 min, 3 h plus tôt)
    // tombent la veille.
    final night = DateTime.utc(2026, 12, 13, 23, 10);
    final source = DemoEspnDataSource(favoriteId: _toulouse, now: () => night);
    final atNight = RugbyRepository(
      dataSource: source,
      competition: top14,
      now: () => night,
    );

    final matches = await atNight.fetchMatches(parisDay(night));
    final yesterday = await atNight.fetchMatches(
      parisDay(night).subtract(const Duration(days: 1)),
    );

    expect(matches, hasLength(6));
    expect(matches.map((m) => m.id), contains(demoFavoriteMatchId));
    expect(yesterday, isEmpty);
  });

  test('la journée suivante à une heure de match', () async {
    final next = await repository.fetchMatches(
      parisDay(_now).add(const Duration(days: 7)),
    );

    expect(next, hasLength(7));
    expect(next.map((m) => parisTime(m.kickoffUtc).hour).toSet(), {14, 16});
  });

  test('de quoi remplir le Multiplex et la page Direct', () async {
    final matches = await today();

    final multiplex = multiplexMatches(matches, _toulouse);
    expect(multiplex.map((m) => m.id), [demoFavoriteMatchId, 'demo-multiplex']);
    expect(soloLiveMatches(matches, _toulouse, multiplex).map((m) => m.id), [
      'demo-direct',
    ]);
  });

  test('la semaine suivante : les 14 clubs jouent, une fois chacun', () async {
    final next = await repository.fetchMatches(
      parisDay(_now.add(const Duration(days: 7))),
    );

    final teams = [
      for (final m in next) ...[m.homeTeam.id, m.awayTeam.id],
    ];
    expect(teams.toSet(), espnTeamNames.keys.toSet());
    expect(teams, hasLength(14));
  });

  test('un jour sans démo : rien', () async {
    expect(
      await repository.fetchMatches(
        parisDay(_now.add(const Duration(days: 2))),
      ),
      isEmpty,
    );
  });

  test(
    'le classement : 14 clubs, le favori troisième, rangs dans l’ordre',
    () async {
      final rows = await repository.fetchStandings(parisDay(_now));

      expect(rows, hasLength(14));
      expect(rows[2].team.id, _toulouse);
      expect([for (final r in rows) r.rank], [for (var i = 1; i <= 14; i++) i]);
      for (final row in rows) {
        expect(row.won + row.drawn + row.lost, 11, reason: row.team.name);
      }
      // Jamais un club devant un autre qui a plus de points.
      for (var i = 1; i < rows.length; i++) {
        expect(
          rows[i].points,
          lessThanOrEqualTo(rows[i - 1].points),
          reason: rows[i].team.name,
        );
      }
    },
  );

  test('les autres compétitions sont vides', () async {
    final cup = competitionById('271937')!;
    final other = RugbyRepository(
      dataSource: demo,
      competition: cup,
      now: () => _now,
    );

    expect(await other.fetchMatches(parisDay(_now)), isEmpty);
  });

  test(
    'la feuille de match : compos, fil cohérent avec le score, forme',
    () async {
      final summary = await demo.fetchSummary('270559', demoFavoriteMatchId);

      final lineup = mapEspnLineup(summary)!;
      expect(lineup.home.starters, hasLength(15));
      expect(lineup.away.replacements, hasLength(8));

      final timeline = mapEspnTimeline(summary);
      expect(timeline, hasLength(5));
      expect((timeline.last.homeScore, timeline.last.awayScore), (10, 6));

      final form = mapEspnForm(summary);
      expect(form.home, hasLength(5));
      expect(form.away, hasLength(5));
      expect(form.headToHead, hasLength(3));
    },
  );

  test('un essai du favori : score et fil suivent', () async {
    demo.scoreTry();

    final favorite = (await today()).firstWhere(
      (m) => m.id == demoFavoriteMatchId,
    );
    expect((favorite.homeScore, favorite.awayScore), (17, 6));
    final timeline = mapEspnTimeline(
      await demo.fetchSummary('270559', demoFavoriteMatchId),
    );
    expect(timeline, hasLength(7));
    expect(timeline.last.clock, "27'");
    expect((timeline.last.homeScore, timeline.last.awayScore), (17, 6));
  });

  test('match inconnu : un résumé vide', () async {
    final summary = await demo.fetchSummary('270559', 'inconnu');

    expect(mapEspnLineup(summary), isNull);
    expect(mapEspnTimeline(summary), isEmpty);
  });
}
