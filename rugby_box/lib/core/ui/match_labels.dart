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

const _shortWeekdays = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
const _weekdays = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];
const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

const _shortMonths = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

/// « 6 déc. » : le jour à Paris, avec le mois abrégé.
String shortDateLabel(DateTime utc) {
  final day = parisTime(utc);
  return '${day.day} ${_shortMonths[day.month - 1]}';
}

/// Le jour du coup d'envoi [kickoffUtc] à Paris, en court : « sam. 12 ».
///
/// Fait à la main : le paquet `intl` pèserait plus lourd que ces trois
/// listes, et l'app ne parle que français.
String shortDayLabel(DateTime kickoffUtc) {
  final day = parisTime(kickoffUtc);
  return '${_shortWeekdays[day.weekday - 1]} ${day.day}';
}

/// Le jour du coup d'envoi [kickoffUtc] vu depuis [nowUtc], à Paris :
/// « Aujourd’hui », « Demain », sinon « Samedi 12 décembre ».
String longDayLabel(DateTime kickoffUtc, DateTime nowUtc) {
  final day = parisDay(kickoffUtc);
  final daysAway = day.difference(parisDay(nowUtc)).inDays;
  if (daysAway == 0) return 'Aujourd’hui';
  if (daysAway == 1) return 'Demain';
  return '${_weekdays[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';
}
