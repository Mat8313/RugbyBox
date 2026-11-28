import '../../../core/domain/match.dart';

/// Le match que joue l'équipe [teamId] (id ESPN) parmi [matches], à domicile
/// ou à l'extérieur, ou `null` si elle ne joue pas.
///
/// Si elle apparaît dans plusieurs matchs, le premier de la liste l'emporte.
Match? findFavoriteMatch(List<Match> matches, String teamId) {
  final Iterable<Match> played = matches.where(
    (m) => m.homeTeam.id == teamId || m.awayTeam.id == teamId,
  );
  final Match? favoriteMatch = played.firstOrNull;
  return favoriteMatch;
}
