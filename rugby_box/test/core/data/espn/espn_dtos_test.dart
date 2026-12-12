import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';

/// Lit une vraie réponse d'ESPN enregistrée dans `test/fixtures/espn/`.
///
/// `flutter test` s'exécute depuis la racine du package : le chemin est
/// donc relatif à `rugby_box/`.
EspnScoreboardDto loadScoreboard(String fileName) {
  final text = File('test/fixtures/espn/$fileName').readAsStringSync();
  final json = jsonDecode(text) as Map<String, dynamic>;
  return EspnScoreboardDto.fromJson(json);
}

/// Lit un vrai classement d'ESPN enregistré dans `test/fixtures/espn/`.
EspnStandingsDto loadStandings(String fileName) {
  final text = File('test/fixtures/espn/$fileName').readAsStringSync();
  final json = jsonDecode(text) as Map<String, dynamic>;
  return EspnStandingsDto.fromJson(json);
}

void main() {
  group('EspnScoreboardDto sur une vraie réponse', () {
    test('lit un match terminé : UBB 40-10 Stade Français', () {
      final scoreboard = loadScoreboard('scoreboard_top14_2026-09-20.json');
      final event = scoreboard.events!.single;
      final competitors = event.competitions!.single.competitors!;

      final ubb = competitors[0];
      final stf = competitors[1];

      expect(ubb.homeAway, "home");
      expect(stf.homeAway, "away");
      expect(ubb.team!.id, '143737');
      expect(stf.team!.id, '25921');
      expect(ubb.score, "40");
      expect(stf.score, "10");
      expect(ubb.team!.displayName, "Bordeaux Begles");
      expect(stf.team!.displayName, "Stade Francais Paris");
      expect(event.id, "604380");
      expect(event.date, "2026-09-20T19:05Z");
      expect(event.status!.type!.state, "post");
      expect(event.status!.type!.name, "STATUS_FINAL");
      expect(event.status!.type!.completed, true);
    });

    test('lit la journée du 26/09, match fantôme compris', () {
      final scoreboard = loadScoreboard('scoreboard_top14_2026-09-26.json');

      final match = scoreboard.events!.firstWhere((e) => e.id == "604385");
      final rct = match.competitions![0].competitors![0];
      final vannes = match.competitions![0].competitors![1];

      expect(scoreboard.events!.length, 7);
      expect(rct.homeAway, "home");
      expect(vannes.homeAway, "away");
      expect(rct.team!.displayName, "Toulon");
      expect(vannes.team!.displayName, "Vannes");
      expect(rct.team!.id, "25986");
      expect(vannes.team!.id, "289337");
      expect(rct.score, "0");
      expect(vannes.score, "0");
    });
  });
  group('EspnStandingsDto sur une vraie réponse', () {
    test('lit le classement du Top 14 (saison 2027) : 14 clubs', () {
      final standings = loadStandings('standings_top14_2027.json');
      final entries = standings.children!.single.standings!.entries!;

      expect(entries.length, 14);

      final toulon = entries.firstWhere((e) => e.team?.id == '25986');
      expect(toulon.team!.displayName, 'Toulon');
    });
  });

  group('EspnSummaryDto sur une vraie réponse', () {
    EspnSummaryDto load(String fileName) => EspnSummaryDto.fromJson(
      jsonDecode(File('test/fixtures/espn/$fileName').readAsStringSync())
          as Map<String, dynamic>,
    );

    test('lit les deux feuilles de match d’avant-match', () {
      final summary = load('summary_604322_avant-match.json');

      expect(summary.rosters, hasLength(2));
      final home = summary.rosters!.first;
      expect(home.homeAway, 'home');
      expect(home.team?.displayName, 'Toulon');
      expect(home.roster, hasLength(23));
      final fullback = home.roster!.first;
      expect(fullback.jersey, '15');
      expect(fullback.athlete?.displayName, 'Marius Domon');
      expect(fullback.athlete?.shortName, 'M. Domon');
    });

    test('lit aussi la feuille d’un match terminé', () {
      final summary = load('live/summary_604385_2026-09-26_18-40.json');

      expect(summary.rosters!.last.team?.displayName, 'Vannes');
      expect(summary.rosters!.last.roster, hasLength(23));
    });

    test('lit l’état, les camps et les événements du match', () {
      final summary = load('summary_leicester_clermont_2026-12-12.json');
      final competition = summary.header!.competitions!.single;

      expect(competition.status?.type?.state, 'post');
      expect(competition.competitors!.first.homeAway, 'home');
      expect(competition.competitors!.first.team?.id, '25903');

      final details = competition.details!;
      expect(details, hasLength(53));
      final firstTry = details.first;
      expect(firstTry.type?.text, 'try');
      expect(firstTry.clock?.displayValue, "8'");
      expect(firstTry.team?.id, '25917');
      expect(firstTry.homeScore, 0);
      expect(firstTry.awayScore, 5);
      expect(firstTry.participants!.single.athlete?.displayName, 'Timeo Frier');
    });

    test('lit la forme et les face-à-face', () {
      final summary = load('summary_leicester_clermont_2026-12-12.json');

      final form = summary.lastFiveGames!;
      expect(form.map((t) => t.team?.id), ['25903', '25917']);
      final last = form.first.events!.first;
      expect(last.gameDate, '2026-12-05T15:05Z');
      expect(last.homeTeamId, '25901');
      expect(last.awayTeamId, '25903');
      expect(last.homeTeamScore, '28');
      expect(last.awayTeamScore, '32');
      expect(last.opponent?.displayName, 'Harlequins');
      expect(
        last.links!.first.href,
        'https://www.espn.com/rugby/match/_/gameId/604641/league/267979',
      );

      final headToHead = summary.headToHeadGames!.single;
      expect(headToHead.team?.id, '25903');
      expect(headToHead.events, hasLength(5));
    });

    test('sans feuille de match : liste absente, pas d’erreur', () {
      expect(EspnSummaryDto.fromJson({}).rosters, isNull);
    });
  });
}
