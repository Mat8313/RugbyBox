import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
import 'package:rugby_box/features/match/domain/lineup.dart';
import 'package:rugby_box/features/match/domain/match_event.dart';
import 'package:rugby_box/features/match/presentation/match_providers.dart';

/// Rend [summary] et note chaque appel.
class _FakeSummarySource implements EspnSummarySource {
  _FakeSummarySource(this.summary);

  final EspnSummaryDto summary;
  final calls = <(String, String)>[];

  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) async {
    calls.add((leagueId, eventId));
    return summary;
  }
}

/// Toujours en panne (réseau coupé).
class _FailingSource implements EspnSummarySource {
  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) =>
      Future.error(Exception('pas de réseau'));
}

EspnSummaryDto _fixture(String fileName) => EspnSummaryDto.fromJson(
  jsonDecode(File('test/fixtures/espn/$fileName').readAsStringSync())
      as Map<String, dynamic>,
);

/// Un résumé dont l'état ESPN est [state] (`pre`, `in`, `post`).
EspnSummaryDto _inState(String state) => EspnSummaryDto.fromJson({
  'header': {
    'competitions': [
      {
        'status': {
          'type': {'state': state},
        },
      },
    ],
  },
});

void main() {
  const match = (competitionId: '272073', matchId: '604322');

  group('summaryRefreshDelay', () {
    test('en direct : comme les scores, toutes les 30 s', () {
      expect(summaryRefreshDelay(_inState('in')), liveRefresh);
    });

    test('avant le match : de temps en temps (la compo peut tomber)', () {
      expect(summaryRefreshDelay(_inState('pre')), soonRefresh);
    });

    test('après le match, ou sans état : plus rien à attendre', () {
      expect(summaryRefreshDelay(_inState('post')), isNull);
      expect(summaryRefreshDelay(EspnSummaryDto.fromJson({})), isNull);
    });
  });

  group('les providers d’un match', () {
    /// Un conteneur qui garde [provider] en vie (ils sont `autoDispose`).
    ProviderContainer containerWith(EspnSummarySource source) {
      final container = ProviderContainer.test(
        overrides: [espnSummarySourceProvider.overrideWithValue(source)],
      );
      container.listen(matchSummaryProvider(match), (_, _) {});
      return container;
    }

    test('va chercher le résumé du bon match', () async {
      final source = _FakeSummarySource(_inState('post'));
      final container = containerWith(source);

      await container.read(matchSummaryProvider(match).future);

      expect(source.calls, [('272073', '604322')]);
    });

    test('la compo vient du résumé', () async {
      final container = containerWith(
        _FakeSummarySource(_fixture('summary_604322_avant-match.json')),
      );
      await container.read(matchSummaryProvider(match).future);

      final lineup = container.read(matchLineupProvider(match)).value;
      expect(lineup?.home.player(15)?.name, 'Marius Domon');
    });

    test('compo pas encore publiée : null', () async {
      final container = containerWith(_FakeSummarySource(_inState('pre')));
      await container.read(matchSummaryProvider(match).future);

      final lineup = container.read(matchLineupProvider(match));
      expect(lineup.hasValue, isTrue);
      expect(lineup.value, isNull);
    });

    test('le fil vient du même résumé, sans second appel', () async {
      final source = _FakeSummarySource(
        _fixture('summary_leicester_clermont_2026-12-12.json'),
      );
      final container = containerWith(source);
      await container.read(matchSummaryProvider(match).future);

      final timeline = container.read(matchTimelineProvider(match)).value!;
      final lineup = container.read(matchLineupProvider(match)).value;
      expect(timeline.first.kind, MatchEventKind.tryScored);
      final form = container.read(matchFormProvider(match)).value!;
      expect(form.home, hasLength(5));
      expect(lineup, isNotNull);
      expect(source.calls, hasLength(1));
    });
  });

  group('panne', () {
    testWidgets('la compo et le fil portent l’erreur pendant le réessai', (
      tester,
    ) async {
      late WidgetRef widgetRef;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            espnSummarySourceProvider.overrideWithValue(_FailingSource()),
          ],
          child: Consumer(
            builder: (_, ref, _) {
              widgetRef = ref;
              ref.watch(matchLineupProvider(match));
              ref.watch(matchTimelineProvider(match));
              ref.watch(matchFormProvider(match));
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();

      final lineup = widgetRef.read(matchLineupProvider(match));
      expect(lineup.error, isA<Exception>());
      // La trace d'origine est gardée, pour le journal.
      expect(lineup.stackTrace, isNot(StackTrace.empty));
      expect(
        widgetRef.read(matchTimelineProvider(match)).error,
        isA<Exception>(),
      );
      expect(widgetRef.read(matchFormProvider(match)).error, isA<Exception>());
    });
  });

  group('rafraîchissement', () {
    Future<_FakeSummarySource> pumpWith(
      WidgetTester tester,
      EspnSummaryDto summary,
    ) async {
      final source = _FakeSummarySource(summary);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [espnSummarySourceProvider.overrideWithValue(source)],
          child: Consumer(
            builder: (_, ref, _) {
              ref.watch(matchSummaryProvider(match));
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();
      return source;
    }

    testWidgets('en direct, le résumé est redemandé après 30 s', (
      tester,
    ) async {
      final source = await pumpWith(tester, _inState('in'));
      expect(source.calls, hasLength(1));

      await tester.pump(liveRefresh);
      await tester.pump();

      expect(source.calls, hasLength(2));
    });

    testWidgets('match fini : plus jamais redemandé', (tester) async {
      final source = await pumpWith(tester, _inState('post'));

      await tester.pump(const Duration(hours: 1));
      await tester.pump();

      expect(source.calls, hasLength(1));
    });

    testWidgets('page fermée pendant le chargement : aucun minuteur ne '
        'reste (il relancerait un provider mort)', (tester) async {
      final pending = Completer<EspnSummaryDto>();
      final open = ValueNotifier(true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            espnSummarySourceProvider.overrideWithValue(
              _PendingSource(pending.future),
            ),
          ],
          child: ValueListenableBuilder(
            valueListenable: open,
            builder: (_, isOpen, _) => isOpen
                ? Consumer(
                    builder: (_, ref, _) {
                      ref.watch(matchSummaryProvider(match));
                      return const SizedBox();
                    },
                  )
                : const SizedBox(),
          ),
        ),
      );
      // La page se ferme : plus personne n'écoute, le résumé est jeté…
      open.value = false;
      await tester.pump();
      // … puis la réponse arrive, celle d'un match en direct.
      pending.complete(_inState('in'));
      await tester.pump();
      // Un minuteur de 30 s posé quand même ferait échouer le test.
      await tester.pump(liveRefresh);
      expect(tester.takeException(), isNull);
    });
  });
}

/// Répond quand [answer] se termine.
class _PendingSource implements EspnSummarySource {
  const _PendingSource(this.answer);

  final Future<EspnSummaryDto> answer;

  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) =>
      answer;
}
