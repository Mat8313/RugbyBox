import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';

/// Fausse source qui ne répond qu'une fois [gate] terminé : laisse le temps
/// de regarder l'état d'un provider pendant son rechargement.
class GatedDataSource implements EspnDataSource {
  GatedDataSource(this._inner, this.gate);

  final EspnDataSource _inner;
  final Future<void> gate;

  @override
  Future<EspnScoreboardDto> fetchScoreboard(String leagueId, DateTime day) =>
      gate.then((_) => _inner.fetchScoreboard(leagueId, day));

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) =>
      gate.then((_) => _inner.fetchStandings(leagueId, season));
}

/// La visite guidée en cours (`true`) ou finie, pour les tests.
final demoSwitchProvider = NotifierProvider<DemoSwitch, bool>(DemoSwitch.new);

class DemoSwitch extends Notifier<bool> {
  @override
  bool build() => true;

  void end() => state = false;
}

/// Branche [demo] à la place d'ESPN tant que [demoSwitchProvider] est vrai,
/// comme `bootstrap()` le fait pendant la visite.
Override demoSourcesWhileSwitchedOn(EspnDataSource demo) =>
    demoSourcesProvider.overrideWith(
      (ref) => ref.watch(demoSwitchProvider)
          ? (data: demo, summary: const _NoSummary())
          : null,
    );

class _NoSummary implements EspnSummarySource {
  const _NoSummary();

  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) =>
      throw UnimplementedError();
}
