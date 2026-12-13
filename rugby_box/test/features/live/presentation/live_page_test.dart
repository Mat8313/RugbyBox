import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/ui/box_palette.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_providers.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
import 'package:rugby_box/features/live/presentation/live_page.dart';
import 'package:rugby_box/features/match/domain/match_event.dart';
import 'package:rugby_box/features/match/presentation/match_page.dart';
import 'package:rugby_box/features/match/presentation/match_providers.dart';

const _clubs = [
  Team(id: '143737', name: 'Union Bordeaux-Bègles', shortName: 'UBB'),
  Team(id: '270567', name: 'Section Paloise', shortName: 'PAU'),
  Team(id: '25922', name: 'Stade Toulousain', shortName: 'TLS'),
  Team(id: '25921', name: 'Stade Français Paris', shortName: 'SFP'),
  Team(id: '25986', name: 'RC Toulon', shortName: 'RCT'),
  Team(id: '289337', name: 'RC Vannes', shortName: 'VAN'),
];

Match _match(
  int i, {
  int hour = 15,
  MatchStatus status = MatchStatus.inProgress,
}) => Match(
  id: 'm$i',
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 12, 12, hour),
  status: status,
  phase: MatchPhase.firstHalf,
  homeTeam: _clubs[2 * i],
  awayTeam: _clubs[2 * i + 1],
  homeScore: 10,
  awayScore: 3,
);

/// Un essai à domicile par minute, de la 1re à la [count]e.
List<MatchEvent> _events(int count) => [
  for (var minute = 1; minute <= count; minute++)
    MatchEvent(
      kind: MatchEventKind.tryScored,
      clock: "$minute'",
      home: true,
      player: 'Joueur $minute',
      homeScore: 5 * minute,
      awayScore: 0,
    ),
];

class _FixedMatches extends MatchesNotifier {
  _FixedMatches(this._matches);

  final List<Match> _matches;

  @override
  Future<List<Match>> build() async => _matches;
}

void main() {
  group('livePagesProvider et soloLiveProvider', () {
    Future<ProviderContainer> container(List<Match> today) async {
      final container = ProviderContainer.test(
        overrides: [
          matchesProvider.overrideWith(() => _FixedMatches(today)),
          favoriteTeamIdProvider.overrideWithValue('25986'),
        ],
      );
      container.listen(livePagesProvider, (_, _) {});
      container.listen(soloLiveProvider, (_, _) {});
      await container.read(matchesProvider.future);
      return container;
    }

    test('un match seul en direct, sans le favori : le Direct', () async {
      final c = await container([_match(0)]);

      expect(c.read(livePagesProvider), (multiplex: false, live: true));
      expect(c.read(soloLiveProvider).map((m) => m.id), ['m0']);
    });

    test('le favori seul en direct : ni Multiplex ni Direct', () async {
      final c = await container([_match(2)]);

      expect(c.read(livePagesProvider), (multiplex: false, live: false));
    });

    test('un créneau à plusieurs : le Multiplex, pas le Direct', () async {
      final c = await container([_match(0), _match(1)]);

      expect(c.read(livePagesProvider), (multiplex: true, live: false));
      expect(c.read(soloLiveProvider), isEmpty);
    });

    test(
      'un créneau à plusieurs et un match seul plus tôt : les deux',
      () async {
        final c = await container([_match(0, hour: 13), _match(1), _match(2)]);

        expect(c.read(livePagesProvider), (multiplex: true, live: true));
        expect(c.read(soloLiveProvider).map((m) => m.id), ['m0']);
      },
    );

    test('rien en direct : rien', () async {
      final c = await container([_match(0, status: MatchStatus.finished)]);

      expect(c.read(livePagesProvider), (multiplex: false, live: false));
    });
  });

  group('LivePage', () {
    late ValueNotifier<List<Match>> live;

    Future<void> pump(
      WidgetTester tester, {
      Size size = const Size(853, 480),
      List<MatchEvent> events = const [],
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: live,
          builder: (_, value, _) => ProviderScope(
            overrides: [
              soloLiveProvider.overrideWithValue(value),
              for (var i = 0; i < _clubs.length ~/ 2; i++)
                matchTimelineProvider((competitionId: top14.id, matchId: 'm$i'))
                    .overrideWithValue(AsyncData(events)),
            ],
            child: MaterialApp(
              theme: ThemeData(extensions: const [BoxPalette.night]),
              home: const Scaffold(
                body: LivePage(interval: Duration(seconds: 12)),
              ),
            ),
          ),
        ),
      );
    }

    setUp(() => live = ValueNotifier([_match(0)]));

    testWidgets('le match en grand et son fil, en paysage et en portrait', (
      tester,
    ) async {
      for (final size in const [Size(853, 480), Size(480, 853)]) {
        await pump(tester, size: size, events: _events(2));

        expect(find.text('Union Bordeaux-Bègles'), findsOneWidget);
        expect(find.text('FIL DU MATCH'), findsOneWidget);
        expect(find.byType(TimelineRow), findsNWidgets(2));
        expect(tester.takeException(), isNull, reason: '$size');
      }
    });

    testWidgets('seulement les derniers événements, le plus récent en haut', (
      tester,
    ) async {
      await pump(tester, events: _events(liveTimelineLength + 2));

      final rows = tester.widgetList<TimelineRow>(find.byType(TimelineRow));
      expect(rows.map((row) => row.event.clock), [
        for (var m = liveTimelineLength + 2; m > 2; m--) "$m'",
      ]);
    });

    testWidgets('pas encore de point : un message', (tester) async {
      await pump(tester);

      expect(find.text('Ni point ni carton pour l’instant.'), findsOneWidget);
    });

    testWidgets('plusieurs matchs : ils tournent, en boucle', (tester) async {
      live.value = [_match(0), _match(1)];
      await pump(tester);

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Union Bordeaux-Bègles'), findsOneWidget);

      await tester.pump(const Duration(seconds: 12));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('Stade Toulousain'), findsOneWidget);
      expect(find.text('Union Bordeaux-Bègles'), findsNothing);

      await tester.pump(const Duration(seconds: 12));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('1 / 2'), findsOneWidget);
    });

    testWidgets('un seul match : pas de compteur, il reste', (tester) async {
      await pump(tester);
      await tester.pump(const Duration(seconds: 30));

      expect(find.text('1 / 1'), findsNothing);
      expect(find.text('Union Bordeaux-Bègles'), findsOneWidget);
    });

    testWidgets('le match montré finit : on passe au suivant', (tester) async {
      live.value = [_match(0), _match(1)];
      await pump(tester);
      await tester.pump(const Duration(seconds: 13));
      expect(find.text('Stade Toulousain'), findsOneWidget);

      live.value = [_match(0)];
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Union Bordeaux-Bègles'), findsOneWidget);
      expect(find.text('Stade Toulousain'), findsNothing);
    });

    testWidgets('plus rien en direct : la page est vide', (tester) async {
      live.value = [];
      await pump(tester);

      expect(find.text('FIL DU MATCH'), findsNothing);
    });
  });
}
