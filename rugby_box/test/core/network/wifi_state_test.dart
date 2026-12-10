import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/network/wifi_state.dart';

void main() {
  group('parseWifiState', () {
    test('lit les trois états de comitup', () {
      expect(parseWifiState('HOTSPOT'), WifiState.hotspot);
      expect(parseWifiState('CONNECTING'), WifiState.connecting);
      expect(parseWifiState('CONNECTED'), WifiState.connected);
    });

    test('tolère espaces, fin de ligne et minuscules', () {
      expect(parseWifiState('  hotspot\n'), WifiState.hotspot);
    });

    test('inconnu pour un fichier absent, vide ou étrange', () {
      expect(parseWifiState(null), WifiState.unknown);
      expect(parseWifiState(''), WifiState.unknown);
      expect(parseWifiState('HOTSPOTX'), WifiState.unknown);
    });
  });

  group('WifiState.needsSetup', () {
    test('seulement pendant que la box attend un réseau', () {
      expect(WifiState.hotspot.needsSetup, isTrue);
      expect(WifiState.connecting.needsSetup, isTrue);
      expect(WifiState.connected.needsSetup, isFalse);
      expect(WifiState.unknown.needsSetup, isFalse);
    });
  });

  group('wifiJoinPayload', () {
    test('réseau ouvert, au format lu par les appareils photo', () {
      expect(wifiJoinPayload('RugbyBox'), 'WIFI:T:nopass;S:RugbyBox;;');
    });

    test('échappe les caractères spéciaux du format', () {
      expect(
        wifiJoinPayload(r'a;b,c:d\e"f'),
        r'WIFI:T:nopass;S:a\;b\,c\:d\\e\"f;;',
      );
    });
  });

  test('constantes partagées avec deploy/comitup.conf', () {
    expect(hotspotName, 'RugbyBox');
    expect(portalAddress, '10.41.0.1');
    expect(wifiStateFile, '/run/rugbybox-wifi/state');
  });

  group('wifiStateProvider', () {
    test('inconnu par défaut (web, tests)', () async {
      final container = ProviderContainer.test();
      container.listen(wifiStateProvider, (_, _) {});

      expect(await container.read(wifiStateProvider.future), WifiState.unknown);
    });

    test('relit l’état régulièrement', () async {
      final states = [WifiState.hotspot, WifiState.connecting];
      var reads = 0;
      final container = ProviderContainer.test(
        overrides: [
          wifiStateReaderProvider.overrideWithValue(
            () async => states[reads++ < 1 ? 0 : 1],
          ),
          wifiPollIntervalProvider.overrideWithValue(
            const Duration(milliseconds: 10),
          ),
        ],
      );
      final seen = <WifiState>[];
      final done = Completer<void>();
      container.listen(wifiStateProvider, (_, next) {
        if (next.value case final state?) seen.add(state);
        if (seen.length == 2 && !done.isCompleted) done.complete();
      }, fireImmediately: true);

      await done.future.timeout(const Duration(seconds: 2));

      expect(seen, [WifiState.hotspot, WifiState.connecting]);
    });

    test('ne prévient pas quand l’état ne change pas', () async {
      var reads = 0;
      final container = ProviderContainer.test(
        overrides: [
          wifiStateReaderProvider.overrideWithValue(() async {
            reads++;
            return WifiState.hotspot;
          }),
          wifiPollIntervalProvider.overrideWithValue(
            const Duration(milliseconds: 5),
          ),
        ],
      );
      var notifications = 0;
      container.listen(wifiStateProvider, (_, _) => notifications++);

      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(reads, greaterThan(3));
      expect(notifications, 1);
    });

    test('regarde toutes les 3 s', () {
      expect(
        ProviderContainer.test().read(wifiPollIntervalProvider),
        const Duration(seconds: 3),
      );
    });
  });
}
