import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../core/network/wifi_setup.dart';
import '../core/time/paris_time.dart';
import '../features/fixtures/presentation/matches_notifier.dart';
import '../features/fixtures/presentation/upcoming_matches_notifier.dart';
import '../features/settings/presentation/settings_notifier.dart';
import '../features/standings/presentation/standings_notifier.dart';

/// Vrai pour une erreur normale dans les secondes qui suivent l'allumage,
/// et qui va se régler toute seule : l'heure pas encore réglée par NTP
/// (~20 s mesurées sur le Pi le 11/12), le réseau pas encore monté (pas de
/// connexion, ou délai dépassé). L'écran de marque l'attend.
///
/// Les autres pannes sont définitives pour lui : ESPN répond mal (statut
/// HTTP, JSON illisible) ou c'est un bug. Attendre ne changerait rien.
bool isTransientStartupError(Object error) =>
    error is ClockNotSyncedException ||
    error is http.ClientException ||
    error is TimeoutException;

/// Vrai quand un chargement est terminé pour l'écran de marque : une
/// valeur, ou une vraie panne (même en attente de réessai). Une erreur
/// passagère ([isTransientStartupError]) compte comme un chargement en
/// cours.
bool isSettled(AsyncValue<Object?> value) {
  if (value.hasValue) return true;
  final error = value.error;
  return error != null && !isTransientStartupError(error);
}

/// Combien de temps montrer l'écran de marque.
class SplashTiming {
  const SplashTiming({
    this.minimum = const Duration(milliseconds: 2500),
    this.maximum = const Duration(seconds: 45),
  });

  /// Assez pour qu'on lise le logo, sans clignoter.
  final Duration minimum;

  /// Jamais bloqué plus longtemps, même sans réseau.
  final Duration maximum;
}

/// Le maximum suit le délai de la page Wi-Fi : le logo passe devant elle,
/// plus long il cacherait le QR code à qui n'a pas de réseau.
final splashTimingProvider = Provider<SplashTiming>(
  (ref) => SplashTiming(maximum: ref.watch(wifiSetupGraceProvider)),
);

/// Vrai quand toutes les pages du carrousel ont leurs données : les matchs
/// du jour, ceux des jours suivants (favori, prochaine journée) et le
/// classement de chaque compétition qui a une page.
///
/// La liste des classements dépend des matchs à venir (une coupe n'a de
/// page que si elle joue bientôt) : on la lit seulement une fois ceux-ci
/// arrivés, sinon on attendrait une liste incomplète.
///
/// Au premier démarrage, rien à attendre : le parcours s'affiche, et la
/// box n'a souvent pas encore de Wi-Fi.
final startupLoadedProvider = Provider<bool>((ref) {
  if (!ref.watch(settingsProvider.select((s) => s.setupDone))) return true;

  final matches = ref.watch(matchesProvider);
  final upcoming = ref.watch(upcomingMatchesProvider);
  if (!isSettled(matches) || !isSettled(upcoming)) return false;

  // Tous lus avant de conclure : chaque `watch` lance son chargement en
  // parallèle (un `every` s'arrêterait au premier pas encore prêt).
  final standings = [
    for (final competition in ref.watch(standingsCompetitionsProvider))
      ref.watch(standingsProvider(competition)),
  ];
  return standings.every(isSettled);
});

/// Vrai tant qu'on montre l'écran de marque : au moins
/// [SplashTiming.minimum], puis jusqu'à ce que [startupLoadedProvider] soit
/// vrai, au plus [SplashTiming.maximum]. Une fois parti, il ne revient pas.
///
/// Désactivé par défaut (tests, web) ; `bootstrap()` l'active.
final splashVisibleProvider = NotifierProvider<SplashNotifier, bool>(
  () => SplashNotifier(enabled: false),
);

class SplashNotifier extends Notifier<bool> {
  SplashNotifier({required this.enabled});

  final bool enabled;

  @override
  bool build() {
    if (!enabled) return false;
    final timing = ref.read(splashTimingProvider);
    var minimumElapsed = false;

    void hideIfReady() {
      if (minimumElapsed && ref.read(startupLoadedProvider)) state = false;
    }

    final minimum = Timer(timing.minimum, () {
      minimumElapsed = true;
      hideIfReady();
    });
    final maximum = Timer(timing.maximum, () => state = false);
    ref.listen(startupLoadedProvider, (_, _) => hideIfReady());
    ref.onDispose(() {
      minimum.cancel();
      maximum.cancel();
    });
    return true;
  }
}
