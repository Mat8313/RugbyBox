import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/home_carousel.dart';
import 'package:rugby_box/app/rugby_box_app.dart';
import 'package:rugby_box/app/splash.dart';
import 'package:rugby_box/app/splash_page.dart';
import 'package:rugby_box/core/config/app_config.dart';
import 'package:rugby_box/core/data/data_providers.dart';

import '../support/memory_data_source.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester, {required bool splash}) =>
      tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(useMockData: false),
            ),
            espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
            splashVisibleProvider.overrideWithBuild((_, _) => splash),
          ],
          child: const RugbyBoxApp(),
        ),
      );

  testWidgets('l’écran de marque cache l’accueil au démarrage', (tester) async {
    await pumpApp(tester, splash: true);

    expect(find.byType(SplashPage), findsOneWidget);
    expect(find.byType(HomeCarousel), findsNothing);
    expect(find.text('Chargement des matchs…'), findsOneWidget);
    expect(find.byKey(const ValueKey('splash-ball')), findsOneWidget);
  });

  testWidgets('puis laisse place au carrousel', (tester) async {
    await pumpApp(tester, splash: false);

    expect(find.byType(SplashPage), findsNothing);
    expect(find.byType(HomeCarousel), findsOneWidget);
  });

  for (final size in const [Size(853, 480), Size(480, 853), Size(320, 200)]) {
    testWidgets('tient sans débordement en $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await pumpApp(tester, splash: true);

      expect(tester.takeException(), isNull);
    });
  }
}
