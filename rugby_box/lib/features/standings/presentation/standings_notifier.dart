import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/current_value.dart';
import '../../../core/data/data_providers.dart';
import '../../../core/domain/competition.dart';
import '../../../core/domain/standing_row.dart';
import '../../../core/time/paris_time.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../../fixtures/presentation/upcoming_matches_notifier.dart';
import '../../settings/presentation/settings_notifier.dart';
import '../domain/standings_pages.dart';

/// Le classement de la saison en cours d'une compétition, trié par poule
/// puis du 1er au dernier (vide pour une compétition sans classement).
///
/// Même règle de réessai que les matchs : une panne prévue est relancée
/// toutes les minutes, un bug reste visible.
final standingsProvider =
    AsyncNotifierProvider.family<
      StandingsNotifier,
      List<StandingRow>,
      Competition
    >(StandingsNotifier.new, retry: retryMatches);

/// Lit le classement auprès du repository, et le relit chaque fois que les
/// matchs se rafraîchissent : c'est `fetchMatches` qui met le cache à jour
/// quand un match se termine.
class StandingsNotifier extends AsyncNotifier<List<StandingRow>> {
  StandingsNotifier(this.competition);

  final Competition competition;

  @override
  Future<List<StandingRow>> build() async {
    final repository = ref.watch(rugbyRepositoryProvider(competition));
    final nowUtc = repository.now();

    // Heure fausse au démarrage : mauvaise saison, on attend NTP.
    if (!isClockPlausible(nowUtc)) throw ClockNotSyncedException(nowUtc);

    // Seule une AsyncData des matchs FINIE est nouvelle : pendant un
    // rafraîchissement, Riverpod émet une AsyncData(isLoading: true) qui
    // garde l'ancienne valeur. Une erreur du scoreboard ne doit pas toucher
    // un classement en cache valide.
    ref.listen(matchesProvider, (previous, next) {
      if (next is AsyncData && !next.isLoading) ref.invalidateSelf();
    });

    return await repository.fetchStandings(parisDay(nowUtc));
  }
}

/// Les compétitions qui ont une page de classement (voir
/// [standingsCompetitions]) : les suivies qui jouent aujourd'hui ou dans
/// les jours qui viennent.
final standingsCompetitionsProvider = Provider<List<Competition>>((ref) {
  final near = [
    ...?ref.watch(matchesProvider).current.value,
    ...?ref.watch(upcomingMatchesProvider).current.value,
  ];
  return standingsCompetitions(ref.watch(followedCompetitionsProvider), near);
});
