import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/data_providers.dart';
import '../../../core/domain/match.dart';
import '../../../core/time/clock_sync.dart';
import '../../../core/time/paris_time.dart';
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

/// Combien de jours on regarde après aujourd'hui : une semaine couvre
/// toujours la journée suivante du Top 14.
const upcomingDays = 7;

/// Des matchs à venir ne bougent pas : un rafraîchissement lent suffit.
const upcomingRefresh = Duration(minutes: 30);

/// Va chercher les matchs des jours suivants, puis se relance toutes les
/// [upcomingRefresh].
class UpcomingMatchesNotifier extends AsyncNotifier<List<Match>> {
  @override
  Future<List<Match>> build() async {
    final repository = ref.watch(rugbyRepositoryProvider);
    final nowUtc = repository.now();
    if (!isClockPlausible(nowUtc) || !ref.read(clockSyncCheckProvider)()) {
      throw ClockNotSyncedException(nowUtc);
    }

    // Minuit UTC porteur des chiffres de Paris : ajouter des jours entiers
    // ne croise jamais de changement d'heure.
    final today = parisDay(nowUtc);

    // Un jour après l'autre : 7 petits appels espacés plutôt qu'une rafale,
    // et la liste sort déjà triée par jour.
    final matches = <Match>[];
    for (var i = 1; i <= upcomingDays; i++) {
      matches.addAll(
        await repository.fetchMatches(today.add(Duration(days: i))),
      );
    }

    final timer = Timer(upcomingRefresh, ref.invalidateSelf);
    ref.onDispose(timer.cancel);

    return matches;
  }
}
