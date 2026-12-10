import '../../../core/domain/match.dart';

/// Les matchs de la page Multiplex parmi [today] : ceux d'un même créneau
/// (même heure de coup d'envoi), favori ([favoriteId]) compris et en
/// premier, le reste dans l'ordre d'ESPN.
///
/// Un créneau compte s'il a au moins deux matchs, dont un en direct. Un
/// match fini y reste (« Terminé ») tant qu'un autre se joue ; quand plus
/// rien ne se joue, la liste est vide et la page sort du carrousel.
///
/// Deux créneaux en direct à la fois (un match en retard) : celui du
/// favori, sinon celui qui a le plus de matchs en direct, sinon le plus
/// récent.
List<Match> multiplexMatches(List<Match> today, String favoriteId) {
  bool isLive(Match match) => match.status == MatchStatus.inProgress;
  bool hasFavorite(Match match) =>
      match.homeTeam.id == favoriteId || match.awayTeam.id == favoriteId;

  final slots = <DateTime, List<Match>>{};
  for (final match in today) {
    (slots[match.kickoffUtc] ??= []).add(match);
  }

  final candidates = [
    for (final MapEntry(key: kickoff, value: matches) in slots.entries)
      if (matches.length >= 2 && matches.any(isLive))
        (
          kickoff: kickoff,
          matches: matches,
          favorite: matches.any(hasFavorite),
          live: matches.where(isLive).length,
        ),
  ];
  if (candidates.isEmpty) return [];

  // Le meilleur créneau en premier : favori, puis nombre en direct, puis le
  // plus récent.
  candidates.sort((a, b) {
    if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
    if (a.live != b.live) return b.live.compareTo(a.live);
    return b.kickoff.compareTo(a.kickoff);
  });

  final chosen = candidates.first.matches;
  return [
    ...chosen.where(hasFavorite),
    ...chosen.where((m) => !hasFavorite(m)),
  ];
}
