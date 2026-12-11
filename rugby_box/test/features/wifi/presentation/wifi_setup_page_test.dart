import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:rugby_box/app/home_carousel.dart';
import 'package:rugby_box/app/rugby_box_app.dart';
import 'package:rugby_box/core/config/app_config.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/network/wifi_setup.dart';
import 'package:rugby_box/core/network/wifi_state.dart';
import 'package:rugby_box/core/ui/box_palette.dart';
import 'package:rugby_box/features/wifi/presentation/wifi_setup_page.dart';

import '../../../support/memory_data_source.dart';

void main() {
  Future<void> pumpPage(
    WidgetTester tester,
    WifiState state, {
    Size size = const Size(853, 480),
    BoxPalette palette = BoxPalette.night,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [palette]),
        home: Scaffold(body: WifiSetupPage(state: state)),
      ),
    );
  }

  group('WifiSetupPage', () {
    testWidgets('dit comment rejoindre le Wi-Fi de la box', (tester) async {
      await pumpPage(tester, WifiState.hotspot);

      expect(find.text('Connecter la box au Wi-Fi'), findsOneWidget);
      expect(find.textContaining('« RugbyBox »'), findsOneWidget);
      expect(find.textContaining('10.41.0.1'), findsOneWidget);
      expect(find.text('En attente d’un réseau Wi-Fi'), findsOneWidget);
      final qr = tester.widget<QrImageView>(find.byType(QrImageView));
      expect(qr.backgroundColor, Colors.white);
    });

    testWidgets('montre l’essai en cours après le choix d’un réseau', (
      tester,
    ) async {
      await pumpPage(tester, WifiState.connecting);

      expect(find.text('Connexion au Wi-Fi choisi…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    for (final size in const [Size(853, 480), Size(480, 853), Size(400, 240)]) {
      testWidgets('tient sans débordement en $size', (tester) async {
        await pumpPage(tester, WifiState.hotspot, size: size);

        expect(tester.takeException(), isNull);
        final qrBox = tester.getRect(find.byType(QrImageView));
        expect(qrBox.width, greaterThan(100));
        expect(
          Offset.zero & size,
          predicate<Rect>((screen) => screen.contains(qrBox.bottomRight)),
        );
      });
    }
  });

  group('Dans l’app', () {
    Future<void> pumpApp(WidgetTester tester, WifiState state) =>
        tester.pumpWidget(
          ProviderScope(
            overrides: [
              appConfigProvider.overrideWithValue(
                const AppConfig(useMockData: false),
              ),
              espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
              wifiStateProvider.overrideWithValue(AsyncData(state)),
              wifiSetupVisibleProvider.overrideWithBuild((_, _) => true),
            ],
            child: const RugbyBoxApp(),
          ),
        );

    testWidgets('remplace le carrousel tant que la box attend un réseau', (
      tester,
    ) async {
      await pumpApp(tester, WifiState.hotspot);

      expect(find.byType(WifiSetupPage), findsOneWidget);
      expect(find.byType(HomeCarousel), findsNothing);
    });

    testWidgets('pendant la connexion aussi', (tester) async {
      await pumpApp(tester, WifiState.connecting);

      expect(find.byType(WifiSetupPage), findsOneWidget);
    });

    for (final state in [WifiState.connected, WifiState.unknown]) {
      testWidgets('carrousel normal quand l’état est $state', (tester) async {
        await pumpApp(tester, state);

        expect(find.byType(WifiSetupPage), findsNothing);
        expect(find.byType(HomeCarousel), findsOneWidget);
      });
    }
  });
}
