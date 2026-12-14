import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/current_value.dart';
import '../core/display/screen_sleep.dart';
import '../core/domain/match.dart';
import '../core/time/clock_sync.dart';
import '../features/fixtures/presentation/matches_notifier.dart';
import '../features/settings/presentation/settings_notifier.dart';

/// Vrai si un des matchs du jour est en cours.
final liveMatchProvider = Provider<bool>(
  (ref) =>
      ref
          .watch(matchesProvider)
          .current
          .value
          ?.any((match) => match.status == MatchStatus.inProgress) ??
      false,
);

/// Tous les combien l'heure est revérifiée.
final screenTickProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 30),
);

/// Vrai si l'écran doit être allumé (voir [isScreenOn]). L'app applique
/// cette valeur au rétroéclairage ; un appui appelle `wake()`.
///
/// Désactivé par défaut (tests, web : toujours allumé) ; `bootstrap()`
/// l'active.
final screenOnProvider = NotifierProvider<ScreenOnNotifier, bool>(
  () => ScreenOnNotifier(enabled: false),
);

class ScreenOnNotifier extends Notifier<bool> {
  ScreenOnNotifier({required this.enabled});

  final bool enabled;
  DateTime? _lastTouchUtc;

  @override
  bool build() {
    if (!enabled) return true;
    final ticker = Timer.periodic(ref.read(screenTickProvider), (_) {
      _update();
    });
    ref.onDispose(ticker.cancel);
    ref.listen(liveMatchProvider, (_, _) => _update());
    ref.listen(
      settingsProvider.select((settings) => settings.setupDone),
      (_, _) => _update(),
    );
    return _compute();
  }

  /// Un appui sur l'écran : allumé pour [wakeDuration].
  void wake() {
    _lastTouchUtc = ref.read(clockProvider)();
    _update();
  }

  void _update() => state = _compute();

  /// Toujours allumé pendant le parcours du premier démarrage : une box
  /// déballée à 6 h ne doit pas s'éteindre au milieu des réglages.
  bool _compute() =>
      !ref.read(settingsProvider).setupDone ||
      isScreenOn(
        nowUtc: ref.read(clockProvider)(),
        clockSynced: ref.read(clockSyncCheckProvider)(),
        liveMatch: ref.read(liveMatchProvider),
        lastTouchUtc: _lastTouchUtc,
      );
}
