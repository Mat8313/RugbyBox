import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/carousel_pages.dart';
import 'package:rugby_box/app/rugby_box_app.dart';
import 'package:rugby_box/core/config/app_config.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/network/wifi_forget.dart';
import 'package:rugby_box/core/ui/box_palette.dart';
import 'package:rugby_box/features/favorite/presentation/favorite_providers.dart';
import 'package:rugby_box/features/onboarding/presentation/onboarding_page.dart';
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

  group('CompetitionsPage', () {
    Future<ProviderContainer> openCompetitions(
      WidgetTester tester, {
      Size size = const Size(853, 480),
      BoxPalette palette = BoxPalette.night,
    }) async {
      final container = await _pumpPage(tester, size: size, palette: palette);
      await tester.tap(find.text('Compétitions suivies · 6'));
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('s’ouvre depuis les réglages, une case par compétition', (
      tester,
    ) async {
      await openCompetitions(tester);

      expect(find.byType(CompetitionsPage), findsOneWidget);
      expect(find.byType(CompetitionChoice), findsNWidgets(10));
      final top = tester.widget<CompetitionChoice>(
        find.widgetWithText(CompetitionChoice, 'Top 14'),
      );
      expect(top.followed, isTrue);
    });

    testWidgets('un appui suit ou ne suit plus la compétition', (tester) async {
      final container = await openCompetitions(tester);

      await tester.tap(find.widgetWithText(CompetitionChoice, 'Premiership'));
      await tester.pump();
      expect(
        container.read(settingsProvider).followedCompetitionIds,
        contains('267979'),
      );

      await tester.tap(find.widgetWithText(CompetitionChoice, 'Premiership'));
      await tester.pump();
      expect(
        container.read(settingsProvider).followedCompetitionIds,
        isNot(contains('267979')),
      );
    });

    testWidgets('« Retour » ramène aux réglages, compteur à jour', (
      tester,
    ) async {
      await openCompetitions(tester);
      await tester.tap(find.widgetWithText(CompetitionChoice, 'Premiership'));
      await tester.pump();

      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();

      expect(find.byType(CompetitionsPage), findsNothing);
      expect(find.text('Compétitions suivies · 7'), findsOneWidget);
    });

    for (final (name, size) in [
      ('paysage', const Size(853, 480)),
      ('portrait', const Size(480, 853)),
    ]) {
      testWidgets('tient dans l’écran en $name', (tester) async {
        await openCompetitions(tester, size: size, palette: BoxPalette.day);

        expect(tester.takeException(), isNull);
        final page = tester.getRect(find.byType(CompetitionsPage));
        for (final element in find.byType(CompetitionChoice).evaluate()) {
          final rect = tester.getRect(find.byWidget(element.widget));
          expect(page.contains(rect.bottomRight), isTrue);
        }
      });
    }
  });

  group('CarouselSettingsPage', () {
    Future<ProviderContainer> openCarousel(
      WidgetTester tester, {
      Size size = const Size(853, 480),
    }) async {
      final container = await _pumpPage(tester, size: size);
      await tester.tap(find.text('Carrousel'));
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('s’ouvre depuis les réglages, le favori d’abord choisi', (
      tester,
    ) async {
      await openCarousel(tester);

      expect(find.byType(CarouselSettingsPage), findsOneWidget);
      expect(find.byType(LiveLockChoice), findsNWidgets(3));
      final favorite = tester.widget<LiveLockChoice>(
        find.widgetWithText(LiveLockChoice, 'Mon équipe d’abord'),
      );
      expect(favorite.selected, isTrue);
    });

    testWidgets('un appui change la page gardée en direct', (tester) async {
      final container = await openCarousel(tester);

      final off = find.widgetWithText(LiveLockChoice, 'Ne rien garder');
      await tester.ensureVisible(off);
      await tester.pumpAndSettle();
      await tester.tap(off);
      await tester.pump();

      expect(container.read(settingsProvider).liveLock, LiveLock.off);
      expect(tester.widget<LiveLockChoice>(off).selected, isTrue);
    });

    testWidgets('une ligne par page possible, dans l’ordre', (tester) async {
      final container = await openCarousel(tester);

      final rows = tester
          .widgetList<CarouselPageRow>(find.byType(CarouselPageRow))
          .map((r) => r.id);
      expect(rows, container.read(allCarouselPagesProvider));
      expect(find.text('Mon équipe'), findsOneWidget);
      expect(find.text('Classement · Top 14'), findsOneWidget);
    });

    Future<void> tapKey(WidgetTester tester, String key) async {
      final finder = find.byKey(ValueKey(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('masquer puis réafficher une page', (tester) async {
      final container = await openCarousel(tester);

      await tapKey(tester, 'visible-matches');
      expect(container.read(settingsProvider).carousel.hidden, {'matches'});

      await tapKey(tester, 'visible-matches');
      expect(container.read(settingsProvider).carousel.hidden, isEmpty);
    });

    testWidgets('descendre une page change l’ordre', (tester) async {
      final container = await openCarousel(tester);

      await tapKey(tester, 'down-favorite');

      expect(container.read(settingsProvider).carousel.order.take(2), [
        'multiplex',
        'favorite',
      ]);
      final rows = tester
          .widgetList<CarouselPageRow>(find.byType(CarouselPageRow))
          .map((r) => r.id);
      expect(rows.take(2), ['multiplex', 'favorite']);
    });

    testWidgets('l’étoile choisit la page d’accueil', (tester) async {
      final container = await openCarousel(tester);

      await tapKey(tester, 'home-matches');

      expect(container.read(settingsProvider).carousel.home, 'matches');
      final row = tester.widget<CarouselPageRow>(
        find.widgetWithText(CarouselPageRow, 'Journée'),
      );
      expect(row.isHome, isTrue);
    });

    testWidgets('choisir la durée par page, ou l’arrêt', (tester) async {
      final container = await openCarousel(tester);

      await tapKey(tester, 'interval-30');
      expect(container.read(settingsProvider).carousel.intervalSeconds, 30);

      // Des pastilles côte à côte, pas une par ligne.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('interval-8'))).dy,
        tester.getTopLeft(find.byKey(const ValueKey('interval-12'))).dy,
      );

      await tapKey(tester, 'interval-0');
      expect(container.read(settingsProvider).carousel.interval, isNull);
      expect(find.text('Arrêt'), findsOneWidget);
    });

    for (final (name, size) in [
      ('paysage', const Size(853, 480)),
      ('portrait', const Size(480, 853)),
    ]) {
      testWidgets('tient dans l’écran en $name', (tester) async {
        await openCarousel(tester, size: size);

        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -3000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('RugbyBoxApp et les réglages', () {
    late _CountingWifiForget wifi;

    Future<ProviderContainer> pumpApp(
      WidgetTester tester,
      Settings settings,
    ) async {
      tester.view.physicalSize = const Size(853, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      wifi = _CountingWifiForget();
      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(useMockData: true),
          ),
          espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
          initialSettingsProvider.overrideWithValue(settings),
          wifiForgetProvider.overrideWithValue(wifi),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RugbyBoxApp(),
        ),
      );
      return container;
    }

    /// Appui long, puis « Remise à zéro » : la question est posée.
    Future<void> askReset(WidgetTester tester) async {
      await tester.longPress(find.byType(Scaffold).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Remise à zéro'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('« Remise à zéro » demande toujours confirmation', (
      tester,
    ) async {
      final container = await pumpApp(
        tester,
        const Settings(favoriteTeamId: '25922'),
      );

      await askReset(tester);

      expect(find.text('Remettre la box à zéro ?'), findsOneWidget);
      expect(container.read(favoriteTeamIdProvider), '25922');
      expect(wifi.calls, 0);
    });

    testWidgets('« Annuler » ne touche à rien', (tester) async {
      final container = await pumpApp(
        tester,
        const Settings(favoriteTeamId: '25922'),
      );
      await askReset(tester);

      await tester.tap(find.text('Annuler'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Remettre la box à zéro ?'), findsNothing);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(container.read(favoriteTeamIdProvider), '25922');
      expect(wifi.calls, 0);
    });

    testWidgets(
      '« Tout effacer » : Wi-Fi oublié, retour au premier démarrage',
      (tester) async {
        final container = await pumpApp(
          tester,
          const Settings(
            favoriteTeamId: '25922',
            orientation: ScreenOrientation.portrait,
          ),
        );
        await askReset(tester);

        await tester.tap(find.text('Tout effacer'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(
          container.read(settingsProvider),
          const Settings(setupDone: false),
        );
        expect(wifi.calls, 1);
        expect(find.byType(SettingsPage), findsNothing);
        expect(find.byType(OnboardingPage), findsOneWidget);
        expect(find.text('Bienvenue !'), findsOneWidget);
      },
    );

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

class _CountingWifiForget implements WifiForget {
  int calls = 0;

  @override
  Future<bool> forgetNetworks() async {
    calls++;
    return true;
  }
}
