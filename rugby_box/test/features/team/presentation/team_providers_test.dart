import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
import 'package:rugby_box/features/fixtures/presentation/upcoming_matches_notifier.dart';
import 'package:rugby_box/features/match/domain/match_form.dart';
import 'package:rugby_box/features/match/presentation/match_providers.dart';
import 'package:rugby_box/features/team/presentation/team_providers.dart';

Team _team(String id) => Team(id: id, name: id, shortName: id);

Match _match(String id, String home, String away, {int day = 13}) => Match(
  id: id,
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 12, day, 14),
  status: MatchStatus.planned,
  homeTeam: _team(home),
  awayTeam: _team(away),
);

PastGame _game(String opponent) => PastGame(
  kickoffUtc: DateTime.utc(2026, 12, 6),
  opponent: _team(opponent),
  atHome: true,
  score: 20,
  opponentScore: 10,
  competition: 'TOP 14',
);

class _FixedMatches extends MatchesNotifier {
  _FixedMatches(this._matches);

  final List<Match> _matches;

  @override
  Future<List<Match>> build() async => _matches;
}

class _FixedUpcoming extends UpcomingMatchesNotifier {
  _FixedUpcoming(this._matches);

  final List<Match> _matches;

  @override
  Future<List<Match>> build() async => _matches;
}

class _FailingUpcoming extends UpcomingMatchesNotifier {
  @override
  Future<List<Match>> build() async => throw Exception('hors ligne');
}

class _NeverUpcoming extends UpcomingMatchesNotifier {
  @override
  Future<List<Match>> build() => Completer<List<Match>>().future;
}

Future<ProviderContainer> _container({
  List<Match> today = const [],
  List<Match> upcoming = const [],
  List<Object> overrides = const [],
}) async {
  final container = ProviderContainer.test(
    retry: (_, _) => null,
    overrides: [
      matchesProvider.overrideWith(() => _FixedMatches(today)),
      upcomingMatchesProvider.overrideWith(() => _FixedUpcoming(upcoming)),
      ...overrides.cast(),
    ],
  );
  await container.read(matchesProvider.future);
  await container.read(upcomingMatchesProvider.future);
  return container;
}

void main() {
  group('teamNextMatchesProvider', () {
    test('ses matchs du jour et des jours suivants', () async {
      final container = await _container(
        today: [_match('1', 'x', 'a', day: 12)],
        upcoming: [_match('2', 'b', 'c'), _match('3', 'd', 'x')],
      );

      final matches = container.read(teamNextMatchesProvider('x')).value!;
      expect([for (final m in matches) m.id], ['1', '3']);
    });

    test('à venir en panne : l’erreur', () async {
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          matchesProvider.overrideWith(() => _FixedMatches(const [])),
          upcomingMatchesProvider.overrideWith(_FailingUpcoming.new),
        ],
      );
      container.listen(upcomingMatchesProvider, (_, _) {});
      await container.read(matchesProvider.future);
      await Future<void>.delayed(Duration.zero);

      final next = container.read(teamNextMatchesProvider('x'));
      expect(next.hasError, isTrue);
      // La trace d'origine, pour le journal.
      expect(next.stackTrace, isNot(StackTrace.empty));
    });

    test('à venir pas encore là : en chargement', () async {
      final container = ProviderContainer.test(
        overrides: [
          matchesProvider.overrideWith(() => _FixedMatches(const [])),
          upcomingMatchesProvider.overrideWith(_NeverUpcoming.new),
        ],
      );
      await container.read(matchesProvider.future);

      expect(container.read(teamNextMatchesProvider('x')).isLoading, isTrue);
    });
  });

  group('teamFormProvider', () {
    const ref = (competitionId: '270559', matchId: '2');
    final form = MatchForm(
      home: [_game('h1')],
      away: [_game('a1'), _game('a2')],
      headToHead: const [],
    );

    test('l’équipe reçoit : la forme de l’équipe qui reçoit', () async {
      final container = await _container(
        upcoming: [_match('2', 'x', 'y')],
        overrides: [matchFormProvider(ref).overrideWithValue(AsyncData(form))],
      );

      final games = container.read(teamFormProvider('x')).value!;
      expect([for (final g in games) g.opponent.id], ['h1']);
    });

    test('l’équipe se déplace : la forme de l’équipe qui se déplace', () async {
      final container = await _container(
        upcoming: [_match('2', 'y', 'x')],
        overrides: [matchFormProvider(ref).overrideWithValue(AsyncData(form))],
      );

      final games = container.read(teamFormProvider('x')).value!;
      expect([for (final g in games) g.opponent.id], ['a1', 'a2']);
    });

    test('aucun match en vue : pas de forme', () async {
      final container = await _container(upcoming: [_match('2', 'y', 'z')]);

      final form = container.read(teamFormProvider('x'));
      expect(form.hasValue, isTrue);
      expect(form.value, isNull);
    });

    test('le résumé en panne : l’erreur', () async {
      final error = Exception('ESPN');
      final trace = StackTrace.current;
      final container = await _container(
        upcoming: [_match('2', 'x', 'y')],
        overrides: [
          matchFormProvider(ref).overrideWithValue(AsyncError(error, trace)),
        ],
      );

      final form = container.read(teamFormProvider('x'));
      expect(form.error, error);
      expect(form.stackTrace, trace);
    });

    test('les matchs pas encore là : en chargement', () async {
      final container = ProviderContainer.test(
        overrides: [
          matchesProvider.overrideWith(() => _FixedMatches(const [])),
          upcomingMatchesProvider.overrideWith(_NeverUpcoming.new),
        ],
      );
      await container.read(matchesProvider.future);

      expect(container.read(teamFormProvider('x')).isLoading, isTrue);
    });
  });
}
