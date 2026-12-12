import '../../../core/data/espn/espn_dtos.dart';

/// Les deux équipes du match d'après l'en-tête du résumé, ou `null` pour
/// un camp absent.
({EspnTeamDto? home, EspnTeamDto? away}) espnSummaryTeams(
  EspnSummaryDto summary,
) {
  final competitors =
      summary.header?.competitions?.firstOrNull?.competitors ??
      const <EspnCompetitorDto>[];
  EspnTeamDto? side(String homeAway) =>
      competitors.where((c) => c.homeAway == homeAway).firstOrNull?.team;
  return (home: side('home'), away: side('away'));
}
