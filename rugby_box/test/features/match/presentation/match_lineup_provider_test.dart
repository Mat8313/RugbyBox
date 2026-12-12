import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/features/match/domain/lineup.dart';
import 'package:rugby_box/features/match/presentation/match_lineup_provider.dart';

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

void main() {
  const ref = (competitionId: '272073', matchId: '604322');

  ProviderContainer containerWith(EspnSummarySource source) =>
      ProviderContainer.test(
        overrides: [espnSummarySourceProvider.overrideWithValue(source)],
      );

  test('va chercher la feuille du bon match et la traduit', () async {
    final source = _FakeSummarySource(
      EspnSummaryDto.fromJson(
        jsonDecode(
          File('test/fixtures/espn/summary_604322_avant-match.json')
              .readAsStringSync(),
        ) as Map<String, dynamic>,
      ),
    );
    final container = containerWith(source);

    final lineup = await container.read(matchLineupProvider(ref).future);

    expect(source.calls, [('272073', '604322')]);
    expect(lineup?.home.player(15)?.name, 'Marius Domon');
  });

  test('feuille pas encore publiée : null', () async {
    final container = containerWith(
      _FakeSummarySource(EspnSummaryDto.fromJson({})),
    );

    expect(await container.read(matchLineupProvider(ref).future), isNull);
  });
}
