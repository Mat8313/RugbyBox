import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/data_providers.dart';
import '../../../core/data/multi_competition.dart';
import '../../../core/data/rugby_repository.dart';
import '../../../core/domain/match.dart';
import '../../../core/time/clock_sync.dart';
import '../../../core/time/paris_time.dart';
import '../../settings/presentation/settings_notifier.dart';

/// Les repositories des compétitions suivies, dans l'ordre du catalogue.
/// Un changement de réglage relance le notifier qui les lit.
List<RugbyRepository> followedRepositories(Ref ref) => [
  for (final competition in ref.watch(followedCompetitionsProvider))
    ref.watch(rugbyRepositoryProvider(competition)),
];

/// Les matchs du jour de toutes les compétitions suivies, avec leur état de
/// chargement.
///
/// L'écran lit `ref.watch(matchesProvider)` et reçoit un `AsyncValue` :
/// chargement, données ou erreur.
final matchesProvider = AsyncNotifierProvider<MatchesNotifier, List<Match>>(
  MatchesNotifier.new,
  retry: retryMatches,
);

/// Règle de réessai de [matchesProvider], appelée par Riverpod après chaque
/// échec de `build`.
///
/// [retryCount] vaut 0 au premier échec, puis 1, 2… Rendre une `Duration`
/// relance `build` après ce délai ; rendre `null` abandonne pour de bon.
Duration? retryMatches(int retryCount, Object error) {
  // L'heure arrive par NTP quelques secondes après le démarrage : vérifier
  // ne coûte qu'une lecture de fichier, on peut réessayer souvent.
  if (error is ClockNotSyncedException) return clockRetry;
  // Panne prévue (réseau, ESPN, classement absent) : elle finira par passer.
  // Un bug (Error) ne se réglera pas tout seul : on le laisse visible.
  if (error is Exception) {
    return const Duration(minutes: 1);
  }
  return null;
}

/// Délai de réessai tant que l'horloge n'est pas synchronisée.
const clockRetry = Duration(seconds: 5);

/// Rythme de rafraîchissement quand un match est en cours.
const liveRefresh = Duration(seconds: 30);

/// Rythme quand un match commence bientôt (ou aurait dû commencer).
const soonRefresh = Duration(minutes: 5);

/// Rythme le reste du temps.
const idleRefresh = Duration(minutes: 30);

/// En deçà de ce délai avant le coup d'envoi, un match « commence bientôt ».
const soonWindow = Duration(hours: 1);

/// Au-delà de ce délai après le coup d'envoi, un match encore `planned` est
/// considéré comme oublié par ESPN (annulé sans être mis à jour).
const forgottenAfter = Duration(hours: 3);

/// Délai avant de redemander les matchs, selon ce qu'ils deviennent.
///
/// Plus il se passe de choses, plus on redemande souvent : inutile de
/// solliciter ESPN toutes les 30 s un mardi sans match.
Duration refreshDelay(List<Match> matches, DateTime nowUtc) {
  final isLive = matches.any((match) => match.status == MatchStatus.inProgress);
  if (isLive) return liveRefresh;

  // Un coup d'envoi passé (différence négative) compte aussi : on attend
  // qu'ESPN passe le match en `inProgress`, souvent avec du retard.
  final startsSoon = matches.any((match) {
    final untilKickoff = match.kickoffUtc.difference(nowUtc);
    return match.status == MatchStatus.planned &&
        untilKickoff < soonWindow &&
        untilKickoff > -forgottenAfter;
  });
  if (startsSoon) return soonRefresh;

  return idleRefresh;
}

/// Va chercher les matchs du jour auprès du repository, puis se relance tout
/// seul au rythme de [refreshDelay].
class MatchesNotifier extends AsyncNotifier<List<Match>> {
  @override
  Future<List<Match>> build() async {
    final nowUtc = ref.watch(clockProvider)();

    // Heure fausse au démarrage (trop ancienne, ou celle du dernier arrêt
    // remise par timesyncd) : on ne demande rien, `retryMatches` relance
    // dans [clockRetry], le temps que NTP mette l'horloge à l'heure.
    if (!isClockPlausible(nowUtc) || !ref.read(clockSyncCheckProvider)()) {
      throw ClockNotSyncedException(nowUtc);
    }

    final matches = await fetchMatchesOfAll(
      followedRepositories(ref),
      parisDay(nowUtc),
    );

    // Relance `build` plus tard. Si le provider est détruit ou relancé
    // avant, le minuteur est annulé : jamais deux minuteurs à la fois.
    if (!ref.mounted) return matches;
    final timer = Timer(refreshDelay(matches, nowUtc), ref.invalidateSelf);
    ref.onDispose(timer.cancel);

    return matches;
  }
}
