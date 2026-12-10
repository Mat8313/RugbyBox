import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/rugby_box_app.dart';
import 'package:rugby_box/core/config/app_config.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/ui/box_palette.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_providers.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';
import 'package:rugby_box/features/settings/presentation/settings_page.dart';

import '../../../support/memory_data_source.dart';

/// La page seule, à la taille [size], dans un `ProviderScope` qu'on garde
/// pour lire les réglages ensuite.
Future<ProviderContainer> _pumpPage(
  WidgetTester tester, {
  Size size = const Size(853, 480),
  BoxPalette palette = BoxPalette.night,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer.test();

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: ThemeData(extensions: [palette]),
        home: const SettingsPage(),
      ),
    ),
  );
  return container;
}

void main() {
  group('SettingsPage', () {
    testWidgets('montre les 14 clubs, le favori en premier choix', (
      tester,
    ) async {
      await _pumpPage(tester);

      expect(find.byType(ClubChoice), findsNWidgets(14));
      final toulon = tester.widget<ClubChoice>(
        find.widgetWithText(ClubChoice, 'RC Toulon'),
      );
      expect(toulon.selected, isTrue);
    });

    testWidgets('un appui sur un club en fait le favori', (tester) async {
      final container = await _pumpPage(tester);

      await tester.tap(find.widgetWithText(ClubChoice, 'Stade Toulousain'));
      await tester.pump();

      expect(container.read(favoriteTeamIdProvider), '25922');
      final toulouse = tester.widget<ClubChoice>(
        find.widgetWithText(ClubChoice, 'Stade Toulousain'),
      );
      expect(toulouse.selected, isTrue);
    });

    testWidgets('un appui sur « Portrait » change l’orientation', (
      tester,
    ) async {
      final container = await _pumpPage(tester);

      await tester.tap(find.text('Portrait'));
      await tester.pump();

      expect(
        container.read(settingsProvider).orientation,
        ScreenOrientation.portrait,
      );
    });

    testWidgets('« Fermer » revient à la page précédente', (tester) async {
      tester.view.physicalSize = const Size(853, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => openSettings(context),
                child: const Text('ouvrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);

      await tester.tap(find.byTooltip('Fermer'));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsPage), findsNothing);
    });

    for (final (name, size) in [
      ('paysage', const Size(853, 480)),
      ('portrait', const Size(480, 853)),
    ]) {
      for (final (theme, palette) in [
        ('jour', BoxPalette.day),
        ('nuit', BoxPalette.night),
      ]) {
        testWidgets('tient dans l’écran en $name, $theme', (tester) async {
          await _pumpPage(tester, size: size, palette: palette);

          // Un débordement aurait fait échouer le test ; tout est visible.
          expect(tester.takeException(), isNull);
          final page = tester.getRect(find.byType(SettingsPage));
          for (final element in find.byType(ClubChoice).evaluate()) {
            final rect = tester.getRect(find.byWidget(element.widget));
            expect(page.contains(rect.center), isTrue);
          }
        });
      }
    }
  });

  group('RugbyBoxApp et les réglages', () {
    Future<void> pumpApp(WidgetTester tester, Settings settings) async {
      tester.view.physicalSize = const Size(853, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(useMockData: true),
            ),
            espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
            initialSettingsProvider.overrideWithValue(settings),
          ],
          child: const RugbyBoxApp(),
        ),
      );
    }

    int quarterTurns(WidgetTester tester) => tester
        .widget<RotatedBox>(find.byKey(const ValueKey('orientation')))
        .quarterTurns;

    testWidgets('un appui long ouvre les réglages', (tester) async {
      await pumpApp(tester, const Settings());

      await tester.longPress(find.byType(Scaffold).first);
      // Pas de `pumpAndSettle` : la roue de chargement tourne sans fin.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(SettingsPage), findsOneWidget);
    });

    testWidgets('en paysage, l’écran n’est pas tourné', (tester) async {
      await pumpApp(tester, const Settings());

      expect(quarterTurns(tester), 0);
    });

    testWidgets('en portrait, tout l’écran est tourné d’un quart de tour', (
      tester,
    ) async {
      await pumpApp(
        tester,
        const Settings(orientation: ScreenOrientation.portrait),
      );

      expect(quarterTurns(tester), portraitQuarterTurns);
      expect(portraitQuarterTurns % 2, 1);
    });
  });
}
