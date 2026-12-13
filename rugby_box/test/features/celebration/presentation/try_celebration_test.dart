import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/celebration/domain/score_event.dart';
import 'package:rugby_box/features/celebration/presentation/celebration_queue.dart';
import 'package:rugby_box/features/celebration/presentation/try_celebration.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_providers.dart';

const _toulon = Team(id: '25921', name: 'RC Toulon', shortName: 'RCT');
const _vannes = Team(id: '289337', name: 'RC Vannes', shortName: 'VAN');

Match _match(int home, int away, {String id = '604385'}) => Match(
  id: id,
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 9, 26, 14, 30),
  status: MatchStatus.inProgress,
  homeTeam: _toulon,
  awayTeam: _vannes,
  homeScore: home,
  awayScore: away,
);

const _try = ScoreEvent(
  team: _toulon,
  home: true,
  kind: ScoreKind.tryScored,
  points: 5,
  homeBefore: 7,
  awayBefore: 10,
  homeAfter: 12,
  awayAfter: 10,
);

/// Le match du favori, qu'un test fait avancer relevé par relevé.
class _FakeFavoriteMatch extends Notifier<AsyncValue<Match?>> {
  @override
  AsyncValue<Match?> build() => const AsyncLoading();

  void set(Match? match) => state = AsyncData(match);
}

final _fakeMatch = NotifierProvider<_FakeFavoriteMatch, AsyncValue<Match?>>(
  _FakeFavoriteMatch.new,
);

ProviderContainer _container() {
  final container = ProviderContainer(
    overrides: [
      favoriteMatchProvider.overrideWith((ref) => ref.watch(_fakeMatch)),
    ],
  );
  addTearDown(container.dispose);
  // La file n'écoute que si quelqu'un la lit.
  container.listen(celebrationQueueProvider, (_, _) {});
  return container;
}

/// Un nouveau relevé du match du favori. La lecture force le calcul du
/// provider dérivé, comme l'écran qui l'affiche : sans elle, deux relevés
/// d'affilée seraient fusionnés (Riverpod recalcule paresseusement).
void _report(ProviderContainer container, Match match) {
  container.read(_fakeMatch.notifier).set(match);
  container.read(favoriteMatchProvider);
}

List<ScoreEvent> _events(ProviderContainer container) => [
  for (final queued in container.read(celebrationQueueProvider)) queued.event,
];

void main() {
  group('CelebrationQueue', () {
    test('un essai du favori entre deux relevés : une animation', () {
      final container = _container();
      _report(container, _match(7, 10));
      _report(container, _match(12, 10));
      expect(_events(container), [_try]);
    });

    test('le premier relevé ne joue rien (pas de relevé d’avant)', () {
      final container = _container();
      _report(container, _match(12, 10));
      expect(_events(container), isEmpty);
    });

    test('un autre match du favori ne se compare pas au précédent', () {
      final container = _container();
      _report(container, _match(0, 0, id: 'hier'));
      _report(container, _match(12, 10));
      expect(_events(container), isEmpty);
    });

    test('done passe à la suivante ; deux animations identiques restent '
        'deux', () {
      final container = _container();
      final queue = container.read(celebrationQueueProvider.notifier);
      queue
        ..add(_try)
        ..add(_try);
      final serials = [
        for (final q in container.read(celebrationQueueProvider)) q.serial,
      ];
      expect(serials.toSet(), hasLength(2));
      queue.done();
      expect(_events(container), [_try]);
      queue
        ..done()
        ..done();
      expect(_events(container), isEmpty);
    });
  });

  group('CelebrationLayer', () {
    Future<ProviderContainer> pumpLayer(WidgetTester tester, Size size) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = _container();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: CelebrationLayer()),
        ),
      );
      return container;
    }

    for (final (name, size) in [
      ('paysage', const Size(853, 480)),
      ('portrait', const Size(480, 853)),
    ]) {
      testWidgets('joue l’animation jusqu’au bout puis s’efface ($name)', (
        tester,
      ) async {
        final container = await pumpLayer(tester, size);
        expect(find.byType(TryCelebration), findsNothing);

        container.read(celebrationQueueProvider.notifier).add(_try);
        await tester.pump();
        expect(find.byType(TryCelebration), findsOneWidget);

        // Au milieu : le nom, le libellé lettre par lettre, le score.
        await tester.pump(const Duration(milliseconds: 3000));
        expect(find.text('RC TOULON'), findsOneWidget);
        for (final letter in ['E', 's', 'a', 'i']) {
          expect(find.text(letter), findsWidgets);
        }
        expect(find.textContaining('12'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pump(celebrationDuration);
        await tester.pump();
        expect(find.byType(TryCelebration), findsNothing);
        expect(container.read(celebrationQueueProvider), isEmpty);
      });
    }

    testWidgets('un appui passe à l’animation suivante', (tester) async {
      final container = await pumpLayer(tester, const Size(853, 480));
      container.read(celebrationQueueProvider.notifier)
        ..add(_try)
        ..add(_try.copyWith(kind: ScoreKind.penalty, points: 3));
      await tester.pump();
      await tester.tap(find.byType(CelebrationLayer));
      await tester.pump();
      expect(_events(container).single.kind, ScoreKind.penalty);
      // Repart de zéro : le libellé n'est pas encore tombé.
      expect(find.text('P'), findsOneWidget);
    });
  });

  test('libellés', () {
    String label(ScoreKind kind, int points) =>
        scoreKindLabel(_try.copyWith(kind: kind, points: points));
    expect(label(ScoreKind.tryScored, 5), 'Essai');
    expect(label(ScoreKind.convertedTry, 7), 'Essai transformé');
    expect(label(ScoreKind.conversion, 2), 'Transformation');
    expect(label(ScoreKind.penalty, 3), 'Pénalité');
    expect(label(ScoreKind.points, 10), '+10 points');
  });
}
