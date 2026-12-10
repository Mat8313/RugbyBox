import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';

import 'fixture_data_source.dart';

/// Fausse source qui rend un scoreboard différent selon le jour demandé, et
/// note chaque jour demandé dans [requestedDays].
///
/// Un jour absent de [scoreboardFileByDay] rend un scoreboard sans match.
class DailyDataSource({
  required final Map<DateTime, String> scoreboardFileByDay,
  required final String standingsFile,
}) implements EspnDataSource {
  final List<DateTime> requestedDays = [];

  @override
  Future<EspnScoreboardDto> fetchScoreboard(
    String leagueId,
    DateTime day,
  ) async {
    requestedDays.add(day);
    final file = scoreboardFileByDay[day];
    if (file == null) return const EspnScoreboardDto(events: []);
    return EspnScoreboardDto.fromJson(await readEspnFixture(file));
  }

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) async =>
      EspnStandingsDto.fromJson(await readEspnFixture(standingsFile));
}
