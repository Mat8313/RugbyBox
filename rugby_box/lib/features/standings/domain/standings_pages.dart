import '../../../core/data/competitions.dart';
import '../../../core/domain/competition.dart';
import '../../../core/domain/match.dart';
import '../../../core/domain/standing_row.dart';

/// Id ESPN du XV de France : sa poule est montrée quand le favori (un club)
/// n'est pas dans la compétition (Coupe du monde).
const franceTeamId = '9';

/// Les compétitions qui ont une page de classement, dans l'ordre de
/// [followed] : le Top 14 toujours, les autres seulement si elles ont un
/// match dans [nearMatches] (aujourd'hui ou les jours suivants). Un
/// classement hors saison n'a rien à dire.
List<Competition> standingsCompetitions(
  List<Competition> followed,
  List<Match> nearMatches,
) {
  final active = {for (final match in nearMatches) match.competition.id};
  return [
    for (final competition in followed)
      if (competition.format.hasTable &&
          (competition == top14 || active.contains(competition.id)))
        competition,
  ];
}

/// Les lignes à afficher : tout un classement unique ; pour des poules,
/// celle du favori, sinon celle de la France, sinon la première.
List<StandingRow> visibleStandingRows(
  List<StandingRow> rows,
  String favoriteId,
) {
  if (rows.isEmpty || rows.first.group == null) return rows;

  String? groupOf(String teamId) =>
      rows.where((row) => row.team.id == teamId).firstOrNull?.group;
  final group =
      groupOf(favoriteId) ?? groupOf(franceTeamId) ?? rows.first.group;
  return [
    for (final row in rows)
      if (row.group == group) row,
  ];
}
