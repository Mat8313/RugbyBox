import '../../../core/data/espn/espn_dtos.dart';
import '../domain/lineup.dart';

/// Les feuilles de match de [summary], ou `null` si ESPN ne les a pas
/// encore (en général publiées la veille ou le jour du match).
///
/// Les camps sont lus par `homeAway`. Un joueur sans numéro ni nom lisible
/// est oublié ; si un camp n'a plus personne, on ne montre rien plutôt
/// qu'une moitié de feuille.
MatchLineup? mapEspnLineup(EspnSummaryDto summary) {
  TeamLineup? side(String homeAway) {
    final roster = summary.rosters
        ?.where((r) => r.homeAway == homeAway)
        .firstOrNull
        ?.roster;
    final players = [
      for (final entry in roster ?? const <EspnRosterEntryDto>[])
        ?_player(entry),
    ]..sort((a, b) => a.number.compareTo(b.number));
    if (players.isEmpty) return null;
    return TeamLineup(
      starters: [
        for (final p in players)
          if (p.number <= lastStarterNumber) p,
      ],
      replacements: [
        for (final p in players)
          if (p.number > lastStarterNumber) p,
      ],
    );
  }

  final home = side('home');
  final away = side('away');
  if (home == null || away == null) return null;
  return MatchLineup(home: home, away: away);
}

LineupPlayer? _player(EspnRosterEntryDto entry) {
  final number = int.tryParse(entry.jersey ?? '');
  final name = entry.athlete?.displayName;
  if (number == null || number < 1 || name == null || name.isEmpty) {
    return null;
  }
  final lastName = entry.athlete?.lastName;
  return LineupPlayer(
    number: number,
    name: name,
    lastName: lastName == null || lastName.isEmpty
        ? _guessLastName(name)
        : lastName,
  );
}

/// Sans nom de famille chez ESPN : tout après le premier espace (« Hayam
/// El Bibouji » → « El Bibouji »). Un nom d'un seul mot reste tel quel :
/// sans espace, `indexOf` rend -1, et on garde tout depuis 0.
String _guessLastName(String name) => name.substring(name.indexOf(' ') + 1);
