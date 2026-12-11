import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'wifi_state.dart';

/// Temps sans réseau avant de montrer la page Wi-Fi. Au démarrage, comitup
/// passe quelques secondes en HOTSPOT avant de joindre le réseau connu
/// (~7 s mesurées sur le Pi le 11/12) : sans ce délai, le QR code clignote.
final wifiSetupGraceProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 45),
);

/// Vrai quand il faut montrer la page Wi-Fi : sans réseau depuis
/// [wifiSetupGraceProvider]. Une fois montrée, elle reste pendant
/// CONNECTING (l'utilisateur vient de choisir son réseau), jusqu'à
/// CONNECTED.
final wifiSetupVisibleProvider = NotifierProvider<WifiSetupNotifier, bool>(
  WifiSetupNotifier.new,
);

class WifiSetupNotifier extends Notifier<bool> {
  /// Le délai en cours, ou écoulé (page montrée) : remis à `null` seulement
  /// quand le réseau revient.
  Timer? _timer;

  @override
  bool build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(wifiStateProvider, (_, next) => _apply(next.value));
    // L'état déjà connu compte aussi. Pas de `fireImmediately` : l'écouteur
    // lirait `state` avant que build l'ait rendu.
    _apply(ref.read(wifiStateProvider).value, building: true);
    return false;
  }

  void _apply(WifiState? wifi, {bool building = false}) {
    if (!(wifi ?? WifiState.unknown).needsSetup) {
      _timer?.cancel();
      _timer = null;
      if (!building) state = false;
    } else {
      _timer ??= Timer(ref.read(wifiSetupGraceProvider), () => state = true);
    }
  }
}
