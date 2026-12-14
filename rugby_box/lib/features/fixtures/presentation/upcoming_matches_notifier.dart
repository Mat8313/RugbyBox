import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/current_value.dart';
import '../../../core/data/multi_competition.dart';
import '../../../core/domain/match.dart';
import '../../../core/time/clock_sync.dart';
import '../../../core/time/paris_time.dart';
import '../../favorite/presentation/favorite_providers.dart';
import '../../settings/presentation/settings_notifier.dart';
import '../domain/next_round.dart';
import 'matches_notifier.dart';

/// Les matchs des [upcomingDays] jours qui suivent aujourd'hui, du plus
/// proche au plus lointain.
///
/// Sert à la section « Prochaine journée » et à la date du prochain match du
/// favori. Aujourd'hui n'en fait pas partie : c'est [matchesProvider], avec
/// son rythme adaptatif, qui s'en charge.
final upcomingMatchesProvider =
    AsyncNotifierProvider<UpcomingMatchesNotifier, List<Match>>(
      UpcomingMatchesNotifier.new,
      retry: retryMatches,
    );

/// La prochaine journée de chaque compétition suivie, tirée des matchs à
/// venir, et celle à montrer d'abord (voir [nextRounds]).
final nextRoundsProvider = Provider<AsyncValue<NextRounds>>((ref) {
  final order = ref.watch(followedCompetitionsProvider);
  final favoriteId = ref.watch(favoriteTeamIdProvider);
  return ref
      .watch(upcomingMatchesProvider)
      .current
      .whenData(
        (upcoming) => nextRounds(upcoming, order, favoriteId: favoriteId),
      );
});

/// Combien de jours on regarde après aujourd'hui. Deux semaines : entre
/// deux journées de Top 14 peut tomber un week-end de coupe d'Europe (vu
/// le 10/12/2026 : prochaine journée à J+9). ESPN ne donne pas de plage de
/// dates pour le rugby : un appel par jour.
const upcomingDays = 14;

/// Des matchs à venir ne bougent pas : un rafraîchissement lent suffit.
const upcomingRefresh = Duration(minutes: 30);

/// Va chercher les matchs des jours suivants, puis se relance toutes les
/// [upcomingRefresh].
class UpcomingMatchesNotifier extends AsyncNotifier<List<Match>> {
  @override
  Future<List<Match>> build() async {
    final repositories = followedRepositories(ref);
    final nowUtc = ref.watch(clockProvider)();
    if (!isClockPlausible(nowUtc) || !ref.read(clockSyncCheckProvider)()) {
      throw ClockNotSyncedException(nowUtc);
    }

    // Minuit UTC porteur des chiffres de Paris : ajouter des jours entiers
    // ne croise jamais de changement d'heure.
    final today = parisDay(nowUtc);

    // Un jour après l'autre : 14 petits appels espacés plutôt qu'une rafale,
    // et la liste sort déjà triée par jour.
    final matches = <Match>[];
    for (var i = 1; i <= upcomingDays; i++) {
      matches.addAll(
        await fetchMatchesOfAll(repositories, today.add(Duration(days: i))),
      );
    }

    // Jeté ou relancé pendant l'attente : `onDispose` ne viendrait plus, le
    // minuteur appellerait un provider mort.
    if (!ref.mounted) return matches;
    final timer = Timer(upcomingRefresh, ref.invalidateSelf);
    ref.onDispose(timer.cancel);

    return matches;
  }
}
