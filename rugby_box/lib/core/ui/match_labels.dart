import '../domain/match.dart';
import '../time/paris_time.dart';

/// L'état d'un match en quelques mots : « 2e mi-temps », « Terminé »…
String matchStatusLabel(Match match) => switch (match.status) {
  MatchStatus.planned => 'À venir',
  MatchStatus.inProgress => switch (match.phase) {
    MatchPhase.firstHalf => '1re mi-temps',
    MatchPhase.halftime => 'Mi-temps',
    MatchPhase.secondHalf => '2e mi-temps',
    null => 'En direct',
  },
  MatchStatus.finished => 'Terminé',
  MatchStatus.postponed => 'Reporté',
  MatchStatus.canceled => 'Annulé',
};

/// L'heure du coup d'envoi à Paris : « 16:35 ».
String kickoffLabel(Match match) {
  final time = parisTime(match.kickoffUtc);
  String twoDigits(int n) => n.toString().padLeft(2, '0');
  return '${twoDigits(time.hour)}:${twoDigits(time.minute)}';
}
