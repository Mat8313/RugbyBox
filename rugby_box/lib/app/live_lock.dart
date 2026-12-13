import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/domain/match.dart';
import '../features/favorite/presentation/favorite_providers.dart';
import '../features/live/presentation/live_page.dart';
import '../features/multiplex/presentation/multiplex_page.dart';
import '../features/settings/domain/settings.dart';
import '../features/settings/presentation/settings_notifier.dart';
import 'screen_power.dart';

/// Les pages du carrousel qu'un match en direct peut garder à l'écran.
enum HomePage { favorite, multiplex, live, matches }

/// La page à garder pendant le direct selon [lock], ou `null` si le
/// carrousel doit tourner : rien ne se joue ([anyLive] faux), ou réglage
/// [LiveLock.off].
///
/// Le Multiplex ([hasMultiplex]) passe avant la page Direct ([hasLive]),
/// qui passe avant la Journée : ils ne montrent que ce qui se joue, la
/// Journée mélange matchs finis et à venir.
HomePage? lockedPage(
  LiveLock lock, {
  required bool anyLive,
  required bool favoriteLive,
  required bool hasMultiplex,
  bool hasLive = false,
}) {
  if (!anyLive) return null;
  final matchesPage = hasMultiplex
      ? HomePage.multiplex
      : hasLive
      ? HomePage.live
      : HomePage.matches;
  return switch (lock) {
    LiveLock.off => null,
    LiveLock.matches => matchesPage,
    LiveLock.favoriteFirst => favoriteLive ? HomePage.favorite : matchesPage,
  };
}

/// La page à garder maintenant (voir [lockedPage]).
final lockedPageProvider = Provider<HomePage?>((ref) {
  final favoriteMatch = ref.watch(favoriteMatchProvider).value;
  return lockedPage(
    ref.watch(settingsProvider.select((s) => s.liveLock)),
    anyLive: ref.watch(liveMatchProvider),
    favoriteLive: favoriteMatch?.status == MatchStatus.inProgress,
    hasMultiplex: ref.watch(
      multiplexProvider.select((matches) => matches.isNotEmpty),
    ),
    hasLive: ref.watch(
      soloLiveProvider.select((matches) => matches.isNotEmpty),
    ),
  );
});
