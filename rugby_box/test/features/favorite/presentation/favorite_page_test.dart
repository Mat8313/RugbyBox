import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/standing_row.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/time/clock_sync.dart';
import 'package:rugby_box/core/ui/box_palette.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_page.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_providers.dart';
import 'package:rugby_box/features/match/presentation/match_page.dart';

const _toulon = Team(id: '25986', name: 'RC Toulon', shortName: 'RCT');
const _vannes = Team(id: '289337', name: 'RC Vannes', shortName: 'VAN');

final _live = Match(
  id: '604385',
  competition: top14,
  // 16 h 35 à Paris.
  kickoffUtc: DateTime.utc(2026, 9, 26, 14, 35),
  status: MatchStatus.inProgress,
  phase: MatchPhase.secondHalf,
  homeTeam: _toulon,
  awayTeam: _vannes,
  homeScore: 7,
  awayScore: 10,
);

const _standing = StandingRow(
  team: _toulon,
  season: 2027,
  rank: 3,
  won: 6,
  drawn: 0,
  lost: 3,
  pointsFor: 240,
  pointsAgainst: 180,
  tryBonus: 3,
  losingBonus: 2,
  points: 29,
);

/// La page seule, avec un match et une ligne de classement donnés, à la
/// taille de l'écran du Pi.
Future<void> _pumpPage(
  WidgetTester tester, {
  required Match? match,
  Size size = const Size(853, 480),
  AsyncValue<Match?>? matchState,
  Match? next,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        favoriteMatchProvider.overrideWithValue(matchState ?? AsyncData(match)),
        favoriteStandingProvider.overrideWithValue(const AsyncData(_standing)),
        nextFavoriteMatchProvider.overrideWithValue(next),
        espnSummarySourceProvider.overrideWithValue(const _NoSummary()),
        // Jeudi 10/12/2026 à Paris.
        clockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 10, 19)),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [BoxPalette.day]),
        home: const Scaffold(body: FavoritePage()),
      ),
    ),
  );
  // Laisse finir le fondu vers la palette du mode direct.
  await tester.pump(const Duration(seconds: 1));
}

/// Une feuille de match jamais publiée.
class _NoSummary implements EspnSummarySource {
  const _NoSummary();

  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) async =>
      EspnSummaryDto.fromJson({});
}

/// Appuie au milieu de la page, puis laisse la page suivante s'ouvrir.
Future<void> _tapPage(WidgetTester tester) async {
  await tester.tap(find.byType(FavoritePage));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

BoxPalette _paletteAround(WidgetTester tester, Finder finder) =>
    BoxPalette.of(tester.element(finder));

void main() {
  testWidgets('En direct : score, phase, et écran embrasé', (tester) async {
    await _pumpPage(tester, match: _live);

    expect(find.textContaining('7'), findsWidgets);
    expect(find.text('2E MI-TEMPS'), findsOneWidget);
    expect(_paletteAround(tester, find.text('2E MI-TEMPS')).glow, isNotNull);
    // Fond noir même de jour (le thème du test est celui du jour).
    expect(
      find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == const Color(0xFF000000),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Avant le match : heure de Paris, écran neutre', (tester) async {
    await _pumpPage(
      tester,
      match: _live.copyWith(
        status: MatchStatus.planned,
        phase: null,
        homeScore: null,
        awayScore: null,
      ),
    );

    expect(find.text('16:35'), findsOneWidget);
    expect(_paletteAround(tester, find.text('16:35')).glow, isNull);
  });

  testWidgets('Sans match : le favori et ses tuiles', (tester) async {
    await _pumpPage(tester, match: null);

    expect(find.text('PAS DE MATCH AUJOURD’HUI'), findsOneWidget);
    expect(find.text('RC TOULON'), findsOneWidget);
    expect(find.text('3e'), findsOneWidget);
  });

  testWidgets('Sans match : la date et l’adversaire du prochain', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      match: null,
      // Samedi 12/12 à 16 h 35, à Vannes.
      next: _live.copyWith(
        kickoffUtc: DateTime.utc(2026, 12, 12, 15, 35),
        status: MatchStatus.planned,
        phase: null,
        homeTeam: _vannes,
        awayTeam: _toulon,
      ),
    );

    expect(find.text('PROCHAIN MATCH'), findsOneWidget);
    expect(find.text('Samedi 12 décembre · 16:35'), findsOneWidget);
    expect(find.text('à RC Vannes'), findsOneWidget);
  });

  testWidgets('Sans match : un prochain à domicile se dit « contre »', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      match: null,
      next: _live.copyWith(
        kickoffUtc: DateTime.utc(2026, 12, 11, 19),
        status: MatchStatus.planned,
        phase: null,
      ),
    );

    expect(find.text('Demain · 20:00'), findsOneWidget);
    expect(find.text('contre RC Vannes'), findsOneWidget);
  });

  testWidgets('Sans match : la coupe du prochain, s’il n’est pas en Top 14', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      match: null,
      next: _live.copyWith(
        competition: competitionById('272073')!,
        kickoffUtc: DateTime.utc(2026, 12, 11, 19),
        status: MatchStatus.planned,
        phase: null,
      ),
    );

    expect(find.text('contre RC Vannes · Challenge Cup'), findsOneWidget);
  });

  testWidgets('Matchs en panne : pas de « pas de match » mensonger', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      match: null,
      matchState: AsyncError(Exception('réseau'), StackTrace.empty),
    );

    expect(find.text('PAS DE MATCH AUJOURD’HUI'), findsNothing);
    expect(find.textContaining('Nouvel essai'), findsOneWidget);
  });

  testWidgets('Portrait étroit : le score n’écrase pas le nom', (tester) async {
    // Écran du Pi lancé avec `--pixel-ratio 2` au lieu de 1,5.
    await _pumpPage(tester, match: _live, size: const Size(360, 640));

    expect(tester.getSize(find.text('RC VANNES')).width, greaterThan(40));
  });

  // Un débordement ferait échouer le test. Les deux dernières tailles :
  // l'écran du Pi au ratio 2 (plus petit que prévu).
  for (final (name, size) in [
    ('paysage', const Size(853, 480)),
    ('portrait', const Size(480, 853)),
    ('paysage étroit', const Size(640, 360)),
    ('portrait étroit', const Size(360, 640)),
  ]) {
    for (final (state, match) in [
      ('en direct', _live),
      ('avant le match', _live.copyWith(status: MatchStatus.planned)),
      ('sans match', null),
      ('sans match, prochain connu', null),
    ]) {
      testWidgets('Tient dans l’écran en $name, $state', (tester) async {
        await _pumpPage(
          tester,
          match: match,
          size: size,
          next: state.contains('prochain')
              ? _live.copyWith(status: MatchStatus.planned)
              : null,
        );

        expect(tester.takeException(), isNull);
      });
    }
  }

  group('appui sur la page', () {
    testWidgets('ouvre le match du jour', (tester) async {
      await _pumpPage(tester, match: _live);
      await _tapPage(tester);

      final page = tester.widget<MatchPage>(find.byType(MatchPage));
      expect(page.match, _live);
    });

    testWidgets('sans match aujourd’hui : ouvre le prochain', (tester) async {
      final next = _live.copyWith(id: '999', status: MatchStatus.planned);
      await _pumpPage(tester, match: null, next: next);
      await _tapPage(tester);

      expect(tester.widget<MatchPage>(find.byType(MatchPage)).match, next);
    });

    testWidgets('ni l’un ni l’autre : rien ne s’ouvre', (tester) async {
      await _pumpPage(tester, match: null);
      await _tapPage(tester);

      expect(find.byType(MatchPage), findsNothing);
    });
  });
}
