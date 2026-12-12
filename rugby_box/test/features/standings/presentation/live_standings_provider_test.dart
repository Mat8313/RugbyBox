import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/domain/competition.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/standing_row.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
import 'package:rugby_box/features/standings/presentation/live_standings_provider.dart';
import 'package:rugby_box/features/standings/presentation/standings_notifier.dart';

const _toulon = Team(id: '25986', name: 'RC Toulon', shortName: 'RCT');
const _pau = Team(id: '270567', name: 'Section Paloise', shortName: 'PAU');
const _castres = Team(id: '25919', name: 'Castres Olympique', shortName: 'CAS');

StandingRow _row(Team team, int rank, int points) => StandingRow(
  team: team,
  season: 2027,
  rank: rank,
  won: 5,
  drawn: 0,
  lost: 5,
  pointsFor: 200,
  pointsAgainst: 200,
  tryBonus: 0,
  losingBonus: 0,
  points: points,
);

final _table = [_row(_pau, 1, 40), _row(_castres, 2, 38), _row(_toulon, 3, 37)];

Match _match(
  MatchStatus status, {
  Competition competition = top14,
  int? homeScore = 31,
  int? awayScore = 10,
}) => Match(
  id: '700',
  competition: competition,
  kickoffUtc: DateTime.utc(2026, 12, 12, 14),
  status: status,
  homeTeam: _toulon,
  awayTeam: _pau,
  homeScore: homeScore,
  awayScore: awayScore,
);

class _FixedMatches extends MatchesNotifier {
  _FixedMatches(this._matches);

  final List<Match> _matches;

  @override
  Future<List<Match>> build() async => _matches;
}

class _FixedStandings extends StandingsNotifier {
  _FixedStandings(super.competition, this._rows);

  final List<StandingRow> _rows;

  @override
  Future<List<StandingRow>> build() async => _rows;
}

class _NeverStandings extends StandingsNotifier {
  _NeverStandings() : super(top14);

  @override
  Future<List<StandingRow>> build() => Completer<List<StandingRow>>().future;
}

/// Toulon marque [homeTries] essais, Pau [awayTries]. `never` : ESPN ne
/// répond jamais.
class _Summary implements EspnSummarySource {
  _Summary(this.homeTries, this.awayTries) : never = false;
  _Summary.never() : homeTries = 0, awayTries = 0, never = true;

  final int homeTries;
  final int awayTries;
  final bool never;

  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) {
    if (never) return Completer<EspnSummaryDto>().future;
    Map<String, Object?> tryBy(String teamId) => {
      'type': {'text': 'try'},
      'clock': {'displayValue': "10'"},
      'team': {'id': teamId},
      'homeScore': 0,
      'awayScore': 0,
    };
    return Future.value(
      EspnSummaryDto.fromJson({
        'header': {
          'competitions': [
            {
              'status': {
                'type': {'state': 'in'},
              },
              'competitors': [
                {
                  'homeAway': 'home',
                  'team': {'id': _toulon.id},
                },
                {
                  'homeAway': 'away',
                  'team': {'id': _pau.id},
                },
              ],
              'details': [
                for (var i = 0; i < homeTries; i++) tryBy(_toulon.id),
                for (var i = 0; i < awayTries; i++) tryBy(_pau.id),
              ],
            },
          ],
        },
      }),
    );
  }
}

Future<ProviderContainer> _container({
  required List<Match> today,
  List<StandingRow>? table,
  EspnSummarySource? summary,
  Competition competition = top14,
}) async {
  final container = ProviderContainer.test(
    overrides: [
      matchesProvider.overrideWith(() => _FixedMatches(today)),
      standingsProvider(competition)
          .overrideWith(() => _FixedStandings(competition, table ?? _table)),
      espnSummarySourceProvider.overrideWithValue(summary ?? _Summary(5, 1)),
    ],
  );
  container.listen(liveStandingsProvider(competition), (_, _) {});
  await container.read(matchesProvider.future);
  await container.read(standingsProvider(competition).future);
  // Le résumé arrive au tour suivant.
  await Future<void>.delayed(Duration.zero);
  return container;
}

void main() {
  test('aucun match en cours : pas de classement en direct', () async {
    final container = await _container(
      today: [_match(MatchStatus.finished), _match(MatchStatus.planned)],
    );

    expect(container.read(liveStandingsProvider(top14)), isNull);
  });

  test('un match en cours ailleurs ne compte pas', () async {
    final container = await _container(
      today: [
        _match(MatchStatus.inProgress, competition: competitionById('271937')!),
      ],
    );

    expect(container.read(liveStandingsProvider(top14)), isNull);
  });

  test('barème pas vérifié : pas de classement en direct', () async {
    final premiership = competitionById('267979')!;
    final container = await _container(
      today: [_match(MatchStatus.inProgress, competition: premiership)],
      competition: premiership,
    );

    expect(container.read(liveStandingsProvider(premiership)), isNull);
  });

  test('classement vide : rien à recalculer', () async {
    final container = await _container(
      today: [_match(MatchStatus.inProgress)],
      table: const [],
    );

    expect(container.read(liveStandingsProvider(top14)), isNull);
  });

  test('Toulon mène avec 4 essais de plus : passe en tête', () async {
    final container = await _container(today: [_match(MatchStatus.inProgress)]);

    final live = container.read(liveStandingsProvider(top14))!;
    expect(live.first.row.team, _toulon);
    // 37 + 4 (victoire) + 1 (bonus offensif).
    expect(live.first.row.points, 42);
    expect(live.first.previousRank, 3);
    expect(live.first.playing, isTrue);
    expect(live.first.row.pointsAgainst, 210);
    final pau = live.firstWhere((s) => s.row.team == _pau).row;
    expect(pau.pointsFor, 210);
  });

  test('classement pas encore chargé : rien en attendant', () async {
    final container = ProviderContainer.test(
      overrides: [
        matchesProvider.overrideWith(
          () => _FixedMatches([_match(MatchStatus.inProgress)]),
        ),
        standingsProvider(top14).overrideWith(_NeverStandings.new),
        espnSummarySourceProvider.overrideWithValue(_Summary(5, 1)),
      ],
    );
    container.listen(liveStandingsProvider(top14), (_, _) {});
    await container.read(matchesProvider.future);

    expect(container.read(liveStandingsProvider(top14)), isNull);
  });

  test('essais pas encore connus : sans bonus offensif', () async {
    final container = await _container(
      today: [_match(MatchStatus.inProgress)],
      summary: _Summary.never(),
    );

    final live = container.read(liveStandingsProvider(top14))!;
    expect(live.first.row.team, _toulon);
    expect(live.first.row.points, 41);
  });

  test('score encore vide au coup d’envoi : 0 – 0', () async {
    final container = await _container(
      today: [_match(MatchStatus.inProgress, homeScore: null, awayScore: null)],
    );

    final live = container.read(liveStandingsProvider(top14))!;
    // Nul provisoire : +2 chacun.
    expect(live.firstWhere((s) => s.row.team == _toulon).row.points, 39);
  });
}
