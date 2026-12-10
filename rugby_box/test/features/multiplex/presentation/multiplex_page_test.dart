import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/ui/box_palette.dart';
import 'package:rugby_box/features/multiplex/presentation/multiplex_page.dart';

const _clubs = [
  Team(id: '25986', name: 'RC Toulon', shortName: 'RCT'),
  Team(id: '289337', name: 'RC Vannes', shortName: 'VAN'),
  Team(id: '143737', name: 'Union Bordeaux-Bègles', shortName: 'UBB'),
  Team(id: '270567', name: 'Section Paloise', shortName: 'PAU'),
  Team(id: '25922', name: 'Stade Toulousain', shortName: 'TLS'),
  Team(id: '25921', name: 'Stade Français Paris', shortName: 'SFP'),
  Team(id: '25917', name: 'ASM Clermont', shortName: 'ASM'),
  Team(id: '25918', name: 'Montpellier Hérault Rugby', shortName: 'MHR'),
  Team(id: '99855', name: 'Racing 92', shortName: 'RAC'),
  Team(id: '25912', name: 'Aviron Bayonnais', shortName: 'BAY'),
];

/// [count] matchs du même créneau, en direct : Toulon–Vannes d'abord.
List<Match> _slot(int count, {int homeScore = 0}) => [
  for (var i = 0; i < count; i++)
    Match(
      id: 'm$i',
      competition: top14,
      kickoffUtc: DateTime.utc(2026, 12, 12, 15, 35),
      status: MatchStatus.inProgress,
      phase: MatchPhase.firstHalf,
      homeTeam: _clubs[2 * i],
      awayTeam: _clubs[2 * i + 1],
      homeScore: i == 0 ? homeScore : 3,
      awayScore: 0,
    ),
];

/// Le nom de l'équipe à domicile du match affiché en grand.
String _bigHome(WidgetTester tester) {
  final texts = tester.widgetList<Text>(
    find.descendant(
      of: find.byKey(const Key('multiplex-big')),
      matching: find.byType(Text),
    ),
  );
  return texts
      .map((text) => text.data)
      .firstWhere((data) => _clubs.any((club) => club.name == data))!;
}

void main() {
  late ValueNotifier<List<Match>> matches;

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(853, 480),
    BoxPalette palette = BoxPalette.night,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: matches,
        builder: (_, value, _) => ProviderScope(
          overrides: [multiplexProvider.overrideWithValue(value)],
          child: MaterialApp(
            theme: ThemeData(extensions: [palette]),
            home: const Scaffold(body: MultiplexPage()),
          ),
        ),
      ),
    );
  }

  setUp(() => matches = ValueNotifier(_slot(3)));

  testWidgets('montre tout le créneau, le premier en grand', (tester) async {
    await pump(tester);

    expect(_bigHome(tester), 'RC Toulon');
    expect(find.byType(MultiplexCard), findsNWidgets(3));
  });

  testWidgets('passe au match suivant toutes les 6 s, en boucle', (
    tester,
  ) async {
    await pump(tester);

    await tester.pump(multiplexRotation);
    await tester.pumpAndSettle();
    expect(_bigHome(tester), 'Union Bordeaux-Bègles');

    await tester.pump(multiplexRotation);
    await tester.pumpAndSettle();
    await tester.pump(multiplexRotation);
    await tester.pumpAndSettle();
    expect(_bigHome(tester), 'RC Toulon');
  });

  testWidgets('un appui sur un petit match le met en grand', (tester) async {
    await pump(tester);

    await tester.tap(find.text('TLS'));
    await tester.pumpAndSettle();

    expect(_bigHome(tester), 'Stade Toulousain');
  });

  testWidgets('un match qui marque passe en grand', (tester) async {
    matches.value = _slot(3);
    await pump(tester);
    await tester.tap(find.text('TLS'));
    await tester.pumpAndSettle();

    // Toulon marque pendant que Toulouse est en grand.
    matches.value = _slot(3, homeScore: 5);
    await tester.pumpAndSettle();

    expect(_bigHome(tester), 'RC Toulon');
  });

  testWidgets('reste sur place quand un score recule (correction)', (
    tester,
  ) async {
    matches.value = _slot(3, homeScore: 7);
    await pump(tester);
    await tester.tap(find.text('TLS'));
    await tester.pumpAndSettle();

    matches.value = _slot(3, homeScore: 5);
    await tester.pumpAndSettle();

    expect(_bigHome(tester), 'Stade Toulousain');
  });

  testWidgets('n’affiche rien sans multiplex', (tester) async {
    matches.value = [];
    await pump(tester);

    expect(find.byType(MultiplexCard), findsNothing);
  });

  for (final (name, size) in [
    ('paysage', const Size(853, 480)),
    ('portrait', const Size(480, 853)),
    ('paysage étroit', const Size(640, 360)),
  ]) {
    for (final count in [2, 3, 5]) {
      testWidgets('$count matchs tiennent dans l’écran en $name', (
        tester,
      ) async {
        matches.value = _slot(count);
        await pump(tester, size: size);

        expect(tester.takeException(), isNull);
        expect(find.byType(MultiplexCard), findsNWidgets(count));
      });
    }
  }
}
