import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/network/wifi_setup.dart';
import 'package:rugby_box/core/network/wifi_state.dart';

void main() {
  late StreamController<WifiState> states;
  late ProviderContainer container;

  setUp(() {
    states = StreamController<WifiState>();
    container = ProviderContainer.test(
      overrides: [
        wifiStateProvider.overrideWith((ref) => states.stream),
        wifiSetupGraceProvider.overrideWithValue(
          const Duration(milliseconds: 60),
        ),
      ],
    );
    container.listen(wifiSetupVisibleProvider, (_, _) {});
  });

  Future<void> emit(WifiState state) async {
    states.add(state);
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));
  bool visible() => container.read(wifiSetupVisibleProvider);

  test('45 s de grâce par défaut', () {
    expect(
      ProviderContainer.test().read(wifiSetupGraceProvider),
      const Duration(seconds: 45),
    );
  });

  test('HOTSPOT bref au démarrage : jamais montrée', () async {
    await emit(WifiState.hotspot);
    await wait(20);
    await emit(WifiState.connecting);
    await emit(WifiState.connected);
    await wait(100);

    expect(visible(), isFalse);
  });

  test('montrée après le délai sans réseau', () async {
    await emit(WifiState.hotspot);
    expect(visible(), isFalse);
    await wait(100);

    expect(visible(), isTrue);
  });

  test('les essais HOTSPOT ↔ CONNECTING ne relancent pas le délai', () async {
    await emit(WifiState.hotspot);
    await wait(40);
    await emit(WifiState.connecting);
    await emit(WifiState.hotspot);
    await wait(40);

    expect(visible(), isTrue);
  });

  test('reste pendant CONNECTING, disparaît à CONNECTED', () async {
    await emit(WifiState.hotspot);
    await wait(100);
    await emit(WifiState.connecting);
    expect(visible(), isTrue);

    await emit(WifiState.connected);
    expect(visible(), isFalse);
  });

  test('le délai repart de zéro après une connexion', () async {
    await emit(WifiState.hotspot);
    await wait(40);
    await emit(WifiState.connected);
    await emit(WifiState.hotspot);
    await wait(40);

    expect(visible(), isFalse);
  });

  test('un état déjà connu au démarrage compte aussi', () async {
    final ready = ProviderContainer.test(
      overrides: [
        wifiStateProvider.overrideWithValue(const AsyncData(WifiState.hotspot)),
        wifiSetupGraceProvider.overrideWithValue(
          const Duration(milliseconds: 20),
        ),
      ],
    );
    ready.listen(wifiSetupVisibleProvider, (_, _) {});
    await wait(60);

    expect(ready.read(wifiSetupVisibleProvider), isTrue);
  });

  test('le délai s’arrête avec l’app', () async {
    await emit(WifiState.hotspot);
    container.dispose();

    // Sans annulation, le minuteur toucherait un notifier détruit.
    await wait(100);
  });
}
