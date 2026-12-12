import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/standing_row.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/ui/box_palette.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_screen.dart';
import 'package:rugby_box/features/match/domain/match_form.dart';
import 'package:rugby_box/features/match/presentation/match_page.dart';
import 'package:rugby_box/features/standings/presentation/standings_notifier.dart';
import 'package:rugby_box/features/team/presentation/team_page.dart';
import 'package:rugby_box/features/team/presentation/team_providers.dart';

const _toulon = Team(id: '25986', name: 'RC Toulon', shortName: 'RCT');

StandingRow _row(int rank, {bool tries = true}) => StandingRow(
  team: rank == 6
      ? _toulon
      : Team(id: 't$rank', name: 'Club $rank', shortName: 'C$rank'),
  season: 2027,
  rank: rank,
  won: 6,
  drawn: 0,
  lost: 5,
  pointsFor: 273,
  pointsAgainst: 243,
  tryBonus: 4,
  losingBonus: 3,
  triesFor: tries ? 34 : null,
  triesAgainst: tries ? 26 : null,
  points: 40 - rank,
);

class _FixedStandings extends StandingsNotifier {
  _FixedStandings(super.competition, this._rows);

  final List<StandingRow> _rows;

  @override
  Future<List<StandingRow>> build() async => _rows;
}

Match _match(String id, Team home, Team away) => Match(
  id: id,
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 12, 19, 14),
  status: MatchStatus.planned,
  homeTeam: home,
  awayTeam: away,
);

PastGame _game(int day) => PastGame(
  kickoffUtc: DateTime.utc(2026, 12, day),
  opponent: const Team(id: 'o', name: 'Section Paloise', shortName: 'PAU'),
  atHome: true,
  score: 20,
  opponentScore: 10,
  competition: 'TOP 14',
);

Future<void> _pump(
  WidgetTester tester, {
  List<StandingRow>? rows,
  List<Match> next = const [],
  List<PastGame>? form = const [],
  Size size = const Size(853, 480),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        standingsProvider(top14).overrideWith(
          () => _FixedStandings(
            top14,
            rows ?? [for (var r = 1; r <= 14; r++) _row(r)],
          ),
        ),
        teamNextMatchesProvider(_toulon.id).overrideWithValue(AsyncData(next)),
        teamFormProvider(_toulon.id).overrideWithValue(AsyncData(form)),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [BoxPalette.night]),
        home: const TeamPage(team: _toulon, competition: top14),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _openTab(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey('tab-$key')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('l’en-tête : le club, son rang et la compétition', (
    tester,
  ) async {
    await _pump(tester);

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('team-name'))).data,
      'RC Toulon',
    );
    expect(find.text('6e · Top 14'), findsOneWidget);
  });

  group('Saison', () {
    testWidgets('ouverte d’abord : bilan, points, essais, bonus', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.text('6V 0N 5D'), findsOneWidget);
      expect(find.text('273 – 243'), findsOneWidget);
      expect(find.text('24,8 – 22,1 par match'), findsOneWidget);
      expect(find.text('34 – 26'), findsOneWidget);
      expect(find.text('+8'), findsOneWidget);
      expect(find.text('4 off. · 3 déf.'), findsOneWidget);
    });

    testWidgets('sans essais chez ESPN : pas de tuile Essais', (tester) async {
      await _pump(
        tester,
        rows: [for (var r = 1; r <= 14; r++) _row(r, tries: false)],
      );

      expect(find.text('ESSAIS'), findsNothing);
      expect(find.text('6V 0N 5D'), findsOneWidget);
    });

    testWidgets('son coin du classement : deux au-dessus, deux en dessous', (
      tester,
    ) async {
      await _pump(tester);

      for (final id in ['t4', 't5', '25986', 't7', 't8']) {
        expect(find.byKey(ValueKey('neighbor-$id')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('neighbor-t3')), findsNothing);
    });

    testWidgets('pas au classement : la fiche s’ouvre sur la Forme', (
      tester,
    ) async {
      await _pump(tester, rows: [_row(1)], form: [_game(6)]);

      expect(find.byType(FormGameRow), findsOneWidget);
    });

    testWidgets('pas au classement, onglet Saison : un message', (
      tester,
    ) async {
      await _pump(tester, rows: [_row(1)]);
      await _openTab(tester, 'season');

      expect(find.textContaining('pas au classement'), findsOneWidget);
    });
  });

  group('Forme', () {
    testWidgets('ses derniers matchs', (tester) async {
      await _pump(tester, form: [_game(6), _game(1)]);
      await _openTab(tester, 'form');

      expect(find.byType(FormGameRow), findsNWidgets(2));
    });

    testWidgets('sans match en vue : on dit pourquoi', (tester) async {
      await _pump(tester, form: null);
      await _openTab(tester, 'form');

      expect(find.textContaining('14 prochains jours'), findsOneWidget);
    });
  });

  group('Matchs', () {
    const lou = Team(id: '143736', name: 'LOU Rugby', shortName: 'LOU');

    testWidgets('ses prochains matchs ; un appui ouvre le match', (
      tester,
    ) async {
      await _pump(tester, next: [_match('1', _toulon, lou)]);
      await _openTab(tester, 'matches');

      expect(find.byType(MatchTile), findsOneWidget);
      await tester.tap(find.byType(MatchTile));
      await tester.pumpAndSettle();
      expect(find.byType(MatchPage), findsOneWidget);
    });

    testWidgets('aucun : un message', (tester) async {
      await _pump(tester);
      await _openTab(tester, 'matches');

      expect(find.textContaining('Pas de match'), findsOneWidget);
    });
  });

  for (final (name, size) in [
    ('paysage', const Size(853, 480)),
    ('portrait', const Size(480, 853)),
  ]) {
    testWidgets('tient dans l’écran en $name', (tester) async {
      await _pump(tester, form: [_game(6)], size: size);
      expect(tester.takeException(), isNull);
      await _openTab(tester, 'form');
      expect(tester.takeException(), isNull);
      await _openTab(tester, 'matches');
      expect(tester.takeException(), isNull);
    });
  }
}
