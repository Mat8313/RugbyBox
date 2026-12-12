import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
import 'package:rugby_box/features/match/presentation/match_page.dart';
import 'package:rugby_box/features/standings/presentation/standings_notifier.dart';
import 'package:rugby_box/features/team/presentation/team_page.dart';

final _match = Match(
  id: '604322',
  competition: competitionById('272073')!,
  kickoffUtc: DateTime.utc(2026, 12, 12, 20),
  status: MatchStatus.planned,
  homeTeam: const Team(id: '25986', name: 'RC Toulon', shortName: 'RCT'),
  awayTeam: const Team(id: '1', name: 'Black Lion', shortName: 'BLA'),
);

/// Répond toujours la même chose (ou ne répond jamais, ou échoue).
class _Source implements EspnSummarySource {
  _Source.of(this._summary) : _error = null, _never = false;
  _Source.failing()
    : _summary = null,
      _error = Exception('pas de réseau'),
      _never = false;
  _Source.never() : _summary = null, _error = null, _never = true;

  final EspnSummaryDto? _summary;
  final Exception? _error;
  final bool _never;

  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) {
    if (_never) return Completer<EspnSummaryDto>().future;
    if (_error case final error?) return Future.error(error);
    return Future.value(_summary);
  }
}

class _FixedMatches extends MatchesNotifier {
  _FixedMatches(this._matches);

  final List<Match> _matches;

  @override
  Future<List<Match>> build() async => _matches;
}

EspnSummaryDto _fixture([String file = 'summary_604322_avant-match.json']) =>
    EspnSummaryDto.fromJson(
      jsonDecode(File('test/fixtures/espn/$file').readAsStringSync())
          as Map<String, dynamic>,
    );

/// Leicester 28 – 14 Clermont, terminé, avec son fil.
final _leicester = Match(
  id: '604300',
  competition: competitionById('271937')!,
  kickoffUtc: DateTime.utc(2026, 12, 12, 13),
  status: MatchStatus.finished,
  homeTeam: const Team(id: '25903', name: 'Leicester Tigers', shortName: 'LEI'),
  awayTeam: const Team(id: '25917', name: 'ASM Clermont', shortName: 'ASM'),
  homeScore: 28,
  awayScore: 14,
);

/// Charge Inter, la police de l'app, pour les tests de mise en page.
Future<void> _loadInter() async {
  final loader = FontLoader('Inter');
  for (final file in Directory('assets/fonts/inter').listSync()) {
    if (file.path.endsWith('.ttf')) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(file.path).readAsBytesSync())),
      );
    }
  }
  await loader.load();
}

Future<void> _pump(
  WidgetTester tester,
  EspnSummarySource source, {
  Size size = const Size(853, 480),
  List<Match>? today,
  Match? opened,
  // Une roue tourne sans fin : `pumpAndSettle` attendrait pour rien.
  bool settle = true,
  // `'Inter'` (chargée par [_loadInter]) pour mesurer comme sur la box ;
  // sinon Ahem, la police des tests, bien plus large.
  String? fontFamily,
  List<Object> overrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        espnSummarySourceProvider.overrideWithValue(source),
        matchesProvider.overrideWith(() => _FixedMatches(today ?? [_match])),
        clockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 12, 17)),
        ...overrides.cast(),
      ],
      child: MaterialApp(
        theme: ThemeData(
          fontFamily: fontFamily,
          extensions: const [BoxPalette.night],
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => openMatch(context, opened ?? _match),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('ouvrir'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
}

class _NoStandings extends StandingsNotifier {
  _NoStandings(super.competition);

  @override
  Future<List<StandingRow>> build() async => const [];
}

void main() {
  testWidgets('un appui sur une équipe de l’affiche ouvre sa fiche', (
    tester,
  ) async {
    await _pump(
      tester,
      _Source.of(_fixture()),
      overrides: [
        standingsProvider(_match.competition)
            .overrideWith(() => _NoStandings(_match.competition)),
      ],
    );

    await tester.tap(find.byKey(ValueKey('header-team-${_match.awayTeam.id}')));
    await tester.pumpAndSettle();

    final page = tester.widget<TeamPage>(find.byType(TeamPage));
    expect(page.team, _match.awayTeam);
    expect(page.competition, _match.competition);
  });

  testWidgets('montre une équipe en grand, l’autre d’un appui', (tester) async {
    await _pump(tester, _Source.of(_fixture()));

    expect(find.text('RC Toulon'), findsWidgets);
    expect(find.text('Black Lion'), findsWidgets);
    // Le favori (Toulon) d'abord : le nom de famille, et le banc.
    expect(find.text('Domon'), findsOneWidget);
    expect(find.text('Slimani'), findsOneWidget);
    expect(find.text('Metreveli'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('switch-away')));
    await tester.pumpAndSettle();

    expect(find.text('Metreveli'), findsOneWidget);
    expect(find.text('Domon'), findsNothing);
  });

  testWidgets('le favori ne joue pas : l’équipe qui reçoit d’abord', (
    tester,
  ) async {
    final other = _match.copyWith(
      homeTeam: const Team(id: '7', name: 'Lions', shortName: 'LIO'),
    );
    await _pump(tester, _Source.of(_fixture()), opened: other, today: [other]);

    expect(find.text('Domon'), findsOneWidget);
  });

  testWidgets('le favori joue à l’extérieur : son équipe d’abord quand même', (
    tester,
  ) async {
    final away = _match.copyWith(
      homeTeam: _match.awayTeam,
      awayTeam: _match.homeTeam,
    );
    await _pump(tester, _Source.of(_fixture()), opened: away, today: [away]);

    // Toulon joue à l'extérieur : sa feuille est celle de l'« away ».
    expect(find.text('Metreveli'), findsOneWidget);
  });

  testWidgets('le score suit le match en direct', (tester) async {
    final live = _match.copyWith(
      status: MatchStatus.inProgress,
      homeScore: 12,
      awayScore: 3,
    );
    await _pump(tester, _Source.of(_fixture()), today: [live]);

    expect(find.text('12 – 3'), findsOneWidget);
  });

  testWidgets('compo pas encore publiée : le dit', (tester) async {
    await _pump(tester, _Source.of(EspnSummaryDto.fromJson({})));

    expect(find.textContaining('pas encore annoncée'), findsOneWidget);
  });

  testWidgets('panne : annonce un nouvel essai', (tester) async {
    await _pump(tester, _Source.failing());

    expect(find.textContaining('Nouvel essai dans 1 minute'), findsOneWidget);
  });

  testWidgets('pendant le chargement : une roue', (tester) async {
    await _pump(tester, _Source.never(), settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('« Retour » revient à l’écran précédent', (tester) async {
    await _pump(tester, _Source.of(_fixture()));

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();

    expect(find.byType(MatchPage), findsNothing);
  });

  for (final (name, size) in [
    ('paysage', const Size(853, 480)),
    ('portrait', const Size(480, 853)),
  ]) {
    testWidgets('tient dans l’écran en $name', (tester) async {
      final longNames = _match.copyWith(
        homeTeam: const Team(
          id: '1',
          name: 'Leicester Tigers',
          shortName: 'LEI',
        ),
        awayTeam: const Team(
          id: '2',
          name: 'ASM Clermont Auvergne',
          shortName: 'ASM',
        ),
      );
      await _pump(
        tester,
        _Source.of(_fixture()),
        size: size,
        today: [longNames],
      );

      expect(tester.takeException(), isNull);
      final page = tester.getRect(find.byType(MatchPage));
      for (final element in find.byType(LineupSpot).evaluate()) {
        final rect = tester.getRect(find.byWidget(element.widget));
        expect(page.contains(rect.center), isTrue);
      }
      expect(find.byType(LineupSpot), findsNWidgets(15));
      // Les noms des équipes en entier dans l'en-tête, même à l'étroit.
      for (final name in ['Leicester Tigers', 'ASM Clermont Auvergne']) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find
              .descendant(of: find.byType(MatchPage), matching: find.text(name))
              .first,
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: name);
      }
    });
  }

  group('fil du match', () {
    Future<void> pumpLeicester(WidgetTester tester) => _pump(
      tester,
      _Source.of(_fixture('summary_leicester_clermont_2026-12-12.json')),
      opened: _leicester,
      today: [_leicester],
    );

    testWidgets('match commencé : le fil d’abord, du plus récent', (
      tester,
    ) async {
      await pumpLeicester(tester);

      // Le plus récent en haut : la dernière transformation (28 – 14).
      final first = tester.widget<TimelineRow>(find.byType(TimelineRow).first);
      expect(first.event.homeScore, 28);
      expect(first.event.awayScore, 14);
      // Le premier essai du match (Frier, 8e) est tout en bas.
      await tester.scrollUntilVisible(find.textContaining('Timeo Frier'), 200);
      final last = tester.widget<TimelineRow>(find.byType(TimelineRow).last);
      expect(last.event.clock, "8'");
      expect(find.textContaining('Essai'), findsWidgets);
    });

    testWidgets('l’onglet Composition montre la compo', (tester) async {
      await pumpLeicester(tester);

      await tester.tap(find.byKey(const ValueKey('tab-lineup')));
      await tester.pumpAndSettle();

      expect(find.byType(LineupSpot), findsNWidgets(15));
      expect(find.byType(TimelineRow), findsNothing);
    });

    testWidgets('match pas commencé : la compo d’abord', (tester) async {
      await _pump(tester, _Source.of(_fixture()));

      expect(find.byType(LineupSpot), findsNWidgets(15));

      await tester.tap(find.byKey(const ValueKey('tab-timeline')));
      await tester.pumpAndSettle();

      expect(find.text('Le fil commence au coup d’envoi.'), findsOneWidget);
    });

    for (final (name, size) in [
      ('paysage', const Size(853, 480)),
      ('portrait', const Size(480, 853)),
    ]) {
      testWidgets('le fil tient dans l’écran en $name', (tester) async {
        tester.view.physicalSize = size;
        await pumpLeicester(tester);

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('forme', () {
    Future<void> openForm(
      WidgetTester tester, {
      EspnSummaryDto? summary,
      Match? match,
      Size size = const Size(853, 480),
      String? fontFamily,
    }) async {
      await _pump(
        tester,
        _Source.of(summary ?? _fixture()),
        opened: match,
        today: [match ?? _match],
        size: size,
        fontFamily: fontFamily,
      );
      await tester.tap(find.byKey(const ValueKey('tab-form')));
      await tester.pumpAndSettle();
    }

    testWidgets('les cinq derniers matchs de chaque équipe', (tester) async {
      await openForm(tester);

      expect(find.byType(FormGameRow), findsNWidgets(10));
      // Toulon a battu Bordeaux-Bègles 20-6 le 6 décembre.
      final first = tester.widget<FormGameRow>(find.byType(FormGameRow).first);
      expect(first.game.score, 20);
      expect(first.game.opponentScore, 6);
      expect(find.textContaining('6 déc.'), findsWidgets);
    });

    testWidgets('jamais affrontés : le dit', (tester) async {
      await openForm(tester);

      expect(find.text('Première rencontre'), findsOneWidget);
    });

    testWidgets('les face-à-face et leur bilan', (tester) async {
      await openForm(
        tester,
        summary: _fixture('summary_leicester_clermont_2026-12-12.json'),
        match: _leicester,
      );

      expect(find.byType(HeadToHeadRow), findsNWidgets(5));
      // Leicester en a gagné 4, Clermont 1.
      expect(find.text('4 – 1'), findsOneWidget);
      expect(find.text('2023'), findsOneWidget);
    });

    testWidgets('ESPN ne donne rien : un message', (tester) async {
      await openForm(tester, summary: EspnSummaryDto.fromJson({}));

      expect(
        find.text('Pas de forme disponible pour ce match.'),
        findsOneWidget,
      );
    });

    for (final (name, size) in [
      ('paysage', const Size(853, 480)),
      ('portrait', const Size(480, 853)),
    ]) {
      testWidgets('la forme tient dans l’écran en $name', (tester) async {
        await tester.runAsync(_loadInter);
        await openForm(
          tester,
          summary: _fixture('summary_leicester_clermont_2026-12-12.json'),
          match: _leicester,
          size: size,
          fontFamily: 'Inter',
        );

        expect(tester.takeException(), isNull);
        final cut = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .where((p) => p.didExceedMaxLines);
        expect(cut.map((p) => p.text.toPlainText()), isEmpty);
      });
    }
  });
}
