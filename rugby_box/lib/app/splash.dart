import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/competitions.dart';
import '../features/fixtures/presentation/matches_notifier.dart';
import '../features/standings/presentation/standings_notifier.dart';

/// Vrai quand un chargement est terminé, bien ou mal : une valeur, ou une
/// erreur (même en attente de réessai). L'écran de marque n'attend pas un
/// réseau qui ne viendra peut-être pas.
bool isSettled(AsyncValue<Object?> value) => value.hasValue || value.hasError;

/// Combien de temps montrer l'écran de marque.
class SplashTiming {
  const SplashTiming({
    this.minimum = const Duration(milliseconds: 2500),
    this.maximum = const Duration(seconds: 15),
  });

  /// Assez pour qu'on lise le logo, sans clignoter.
  final Duration minimum;

  /// Jamais bloqué plus longtemps, même sans réseau.
  final Duration maximum;
}

final splashTimingProvider = Provider<SplashTiming>(
  (ref) => const SplashTiming(),
);

/// Les données de la première page : les matchs, et le classement du
/// Top 14 (forme et rang du favori).
final startupLoadedProvider = Provider<bool>(
  (ref) =>
      isSettled(ref.watch(matchesProvider)) &&
      isSettled(ref.watch(standingsProvider(top14))),
);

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
