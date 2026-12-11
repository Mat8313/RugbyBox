import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Le rétroéclairage de l'écran.
abstract interface class Backlight {
  /// Allume (luminosité d'avant) ou éteint l'écran. Ne lève jamais.
  Future<void> setOn(bool on);
}

/// Pas d'écran à piloter (PC, web, tests).
class NoBacklight implements Backlight {
  const NoBacklight();

  @override
  Future<void> setOn(bool on) async {}
}

/// Aucun pilotage par défaut ; `bootstrap()` fournit celui du Pi.
final backlightProvider = Provider<Backlight>((ref) => const NoBacklight());
