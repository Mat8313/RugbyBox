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

/// Les groupes d'un classement, et celui à montrer d'abord ([start], un
/// index dans [groups]).
typedef StandingPools = ({List<List<StandingRow>> groups, int start});

/// Le classement découpé en groupes, dans l'ordre des poules : tout un
/// classement unique ; pour des poules, chaque poule. On commence par celle
/// du favori, sinon celle de la France, sinon la première.
StandingPools standingPools(List<StandingRow> rows, String favoriteId) {
  if (rows.isEmpty) return (groups: const [], start: 0);
  if (rows.first.group == null) return (groups: [rows], start: 0);

  final names = <String?>[];
  for (final row in rows) {
    if (!names.contains(row.group)) names.add(row.group);
  }
  String? groupOf(String teamId) =>
      rows.where((row) => row.team.id == teamId).firstOrNull?.group;
  final first = groupOf(favoriteId) ?? groupOf(franceTeamId);

  return (
    groups: [
      for (final name in names)
        [
          for (final row in rows)
            if (row.group == name) row,
        ],
    ],
    start: first == null ? 0 : names.indexOf(first),
  );
}

/// La ligne de [teamId] et ses voisines dans sa poule : [radius] au-dessus
/// et autant en dessous. En tête ou en bas, la fenêtre glisse pour garder
/// le même nombre de lignes. Une équipe absente : rien.
List<StandingRow> standingNeighbors(
  List<StandingRow> rows,
  String teamId, {
  int radius = 2,
}) {
  final team = rows.where((row) => row.team.id == teamId).firstOrNull;
  if (team == null) return const [];

  final pool = [
    for (final row in rows)
      if (row.group == team.group) row,
  ];
  final index = pool.indexOf(team);
  final size = 2 * radius + 1;
  if (pool.length <= size) return pool;
  final start = (index - radius).clamp(0, pool.length - size);
  return pool.sublist(start, start + size);
}
