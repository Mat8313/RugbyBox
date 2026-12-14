import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/current_value.dart';
import '../features/favorite/presentation/favorite_providers.dart';
import '../features/live/presentation/live_page.dart';
import '../features/settings/domain/carousel_settings.dart';
import '../features/settings/presentation/settings_notifier.dart';
import '../features/standings/domain/standings_pages.dart';
import '../features/standings/presentation/standings_notifier.dart';
import 'live_lock.dart';

/// Toutes les pages que le carrousel peut montrer, dans l'ordre de départ,
/// pour l'écran de réglage : le Multiplex, le Direct, et une page par compétition
/// suivie qui a un classement, même hors saison.
final allCarouselPagesProvider = Provider<List<String>>(
  (ref) => [
    CarouselPageIds.favorite,
    CarouselPageIds.multiplex,
    CarouselPageIds.live,
    CarouselPageIds.matches,
    for (final competition in ref.watch(followedCompetitionsProvider))
      if (competition.format.hasTable)
        CarouselPageIds.standings(competition.id),
  ],
);

/// Les pages du carrousel en ce moment ([CarouselPageIds]), rangées selon
/// les réglages : le Multiplex seulement pendant un créneau en direct, le
/// Direct seulement pour un match en direct qui n'a pas d'autre page, un
/// classement seulement pour une compétition qui joue bientôt (voir
/// [standingsCompetitionsProvider]).
final carouselPagesProvider = Provider<List<String>>((ref) {
  final live = ref.watch(livePagesProvider);
  return arrangeCarousel([
    CarouselPageIds.favorite,
    if (live.multiplex) CarouselPageIds.multiplex,
    if (live.live) CarouselPageIds.live,
    CarouselPageIds.matches,
    for (final competition in ref.watch(standingsCompetitionsProvider))
      CarouselPageIds.standings(competition.id),
  ], ref.watch(settingsProvider.select((s) => s.carousel)));
});

/// Pour chaque page de [carouselPagesProvider], le nombre de durées qu'elle
/// reste à l'écran : une par poule pour un classement en poules, une par
/// match pour le Direct, qui les font tourner à la même cadence ; une pour
/// les autres.
final carouselSlotsProvider = Provider<List<int>>((ref) {
  final favoriteId = ref.watch(favoriteTeamIdProvider);
  final competitions = {
    for (final competition in ref.watch(standingsCompetitionsProvider))
      CarouselPageIds.standings(competition.id): competition,
  };
  final live = ref.watch(soloLiveProvider.select((matches) => matches.length));
  return [
    for (final id in ref.watch(carouselPagesProvider))
      if (id == CarouselPageIds.live)
        live < 1 ? 1 : live
      else
        switch (competitions[id]) {
          null => 1,
          final competition => switch (standingPools(
            ref.watch(standingsProvider(competition)).current.value ?? const [],
            favoriteId,
          ).groups.length) {
            0 => 1,
            final groups => groups,
          },
        },
  ];
});

/// La place dans [pages] de la page à garder en direct, ou `null`.
///
/// Une page masquée n'est pas gardée ; le Multiplex masqué laisse la place
/// à la Journée.
int? lockedPageIndex(HomePage? page, List<String> pages) {
  int? find(String id) {
    final index = pages.indexOf(id);
    return index < 0 ? null : index;
  }

  return switch (page) {
    null => null,
    HomePage.favorite => find(CarouselPageIds.favorite),
    HomePage.multiplex =>
      find(CarouselPageIds.multiplex) ?? find(CarouselPageIds.matches),
    HomePage.live =>
      find(CarouselPageIds.live) ?? find(CarouselPageIds.matches),
    HomePage.matches => find(CarouselPageIds.matches),
  };
}
