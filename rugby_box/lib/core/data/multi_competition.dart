import 'package:logging/logging.dart';

import '../domain/match.dart';
import 'rugby_repository.dart';

final _log = Logger('Competitions');

/// Les matchs de [day] dans toutes les compétitions de [repositories],
/// triés par coup d'envoi (à égalité : l'ordre des compétitions, puis
/// celui d'ESPN).
///
/// Les compétitions sont demandées en même temps. Une panne prévue
/// (`Exception`) ne cache que sa compétition, notée en `warning` ; si
/// toutes tombent, la première erreur remonte (et le notifier réessaie).
/// Un bug (`Error`) remonte toujours.
Future<List<Match>> fetchMatchesOfAll(
  List<RugbyRepository> repositories,
  DateTime day,
) async {
  final results = await Future.wait([
    for (final repository in repositories) _attempt(repository, day),
  ]);

  final found = <(int, int, Match)>[];
  Exception? firstError;
  for (final (index, (matches, error)) in results.indexed) {
    if (error != null) {
      firstError ??= error;
      _log.warning(
        '${repositories[index].competition.name} indisponible',
        error,
      );
      continue;
    }
    for (final (position, match) in matches!.indexed) {
      found.add((index, position, match));
    }
  }

  if (found.isEmpty && firstError != null) throw firstError;

  // `sort` n'est pas stable en Dart : l'égalité se départage à la main.
  found.sort((a, b) {
    final byKickoff = a.$3.kickoffUtc.compareTo(b.$3.kickoffUtc);
    if (byKickoff != 0) return byKickoff;
    final byCompetition = a.$1.compareTo(b.$1);
    if (byCompetition != 0) return byCompetition;
    return a.$2.compareTo(b.$2);
  });
  return [for (final (_, _, match) in found) match];
}

/// Les matchs de [repository], ou la panne prévue qui les a empêchés.
Future<(List<Match>?, Exception?)> _attempt(
  RugbyRepository repository,
  DateTime day,
) async {
  try {
    return (await repository.fetchMatches(day), null);
  } on Exception catch (error) {
    return (null, error);
  }
}
