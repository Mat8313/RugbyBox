import '../../../core/domain/match.dart';

/// Les matchs en direct parmi [today] qui n'ont pas déjà leur page : ni
/// celui du favori ([favoriteId], qui a la sienne), ni ceux du Multiplex
/// ([multiplex]). Dans l'ordre de [today].
///
/// C'est la liste de la page « Direct » : un match seul sur son créneau
/// (ou dans un créneau que le Multiplex n'a pas retenu) n'aurait sinon
/// qu'une ligne dans la Journée. Un match fini en sort aussitôt : la
/// Journée garde son résultat.
List<Match> soloLiveMatches(
  List<Match> today,
  String favoriteId,
  List<Match> multiplex,
) {
  final inMultiplex = {for (final match in multiplex) match.id};
  return [
    for (final match in today)
      if (match.status == MatchStatus.inProgress &&
          match.homeTeam.id != favoriteId &&
          match.awayTeam.id != favoriteId &&
          !inMultiplex.contains(match.id))
        match,
  ];
}
