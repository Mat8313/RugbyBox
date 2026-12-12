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

/// Le classement découpé en groupes à montrer l'un après l'autre : tout
/// un classement unique ; pour des poules, chaque poule, en commençant par
/// celle du favori, sinon celle de la France, sinon la première. Les
/// autres suivent dans l'ordre.
List<List<StandingRow>> standingGroups(
  List<StandingRow> rows,
  String favoriteId,
) {
  if (rows.isEmpty) return const [];
  if (rows.first.group == null) return [rows];

  final names = <String?>[];
  for (final row in rows) {
    if (!names.contains(row.group)) names.add(row.group);
  }
  String? groupOf(String teamId) =>
      rows.where((row) => row.team.id == teamId).firstOrNull?.group;
  final first = groupOf(favoriteId) ?? groupOf(franceTeamId) ?? names.first;

  return [
    for (final name in [first, ...names.where((n) => n != first)])
      [
        for (final row in rows)
          if (row.group == name) row,
      ],
  ];
}
