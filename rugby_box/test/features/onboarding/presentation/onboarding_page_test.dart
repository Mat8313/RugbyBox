import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/rugby_box_app.dart';
import 'package:rugby_box/core/config/app_config.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/network/wifi_state.dart';
import 'package:rugby_box/features/onboarding/presentation/onboarding_page.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';
import 'package:rugby_box/features/settings/presentation/settings_page.dart';
import 'package:rugby_box/features/tutorial/presentation/tutorial_notifier.dart';

import '../../../support/memory_data_source.dart';

/// L'app entière, au premier démarrage (ou non), à la taille [size].
Future<ProviderContainer> _pumpApp(
  WidgetTester tester, {
  Size size = const Size(853, 480),
  Settings settings = const Settings(setupDone: false),
  WifiState wifi = WifiState.unknown,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer.test(
    overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(useMockData: true)),
      espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
      initialSettingsProvider.overrideWithValue(settings),
      wifiStateProvider.overrideWith((ref) => Stream.value(wifi)),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const RugbyBoxApp()),
  );
  await _settle(tester);
  return container;
}

/// Laisse finir le fondu entre deux étapes. Pas de `pumpAndSettle` : les
/// roues de chargement du carrousel tournent sans fin.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await _settle(tester);
}

void main() {
  for (final (name, size) in const [
    ('paysage', Size(853, 480)),
    ('portrait', Size(480, 853)),
  ]) {
    testWidgets('le parcours complet, en $name, enregistre chaque choix', (
      tester,
    ) async {
      final container = await _pumpApp(tester, size: size);

      expect(find.text('Bienvenue !'), findsOneWidget);
      await _tapText(tester, 'Commencer');

      expect(find.text('La box est connectée à Internet.'), findsOneWidget);
      expect(find.text('1 / 4'), findsOneWidget);
      await _tapText(tester, 'Suivant');

      expect(find.text('Votre équipe'), findsOneWidget);
      await tester.tap(find.widgetWithText(ClubChoice, 'Stade Toulousain'));
      await _settle(tester);
      expect(container.read(settingsProvider).favoriteTeamId, '25922');
      await _tapText(tester, 'Suivant');

      expect(find.text('Sens de la box'), findsOneWidget);
      await _tapText(tester, 'Portrait');
      expect(
        container.read(settingsProvider).orientation,
        ScreenOrientation.portrait,
      );
      await _tapText(tester, 'Suivant');

      expect(find.text('Compétitions suivies'), findsOneWidget);
      await tester.tap(find.widgetWithText(CompetitionChoice, 'Premiership'));
      await _settle(tester);
      expect(
        container.read(settingsProvider).followedCompetitionIds,
        contains('267979'),
      );
      expect(container.read(settingsProvider).setupDone, isFalse);
      await _tapText(tester, 'Visiter la box');

      // Fini : l'accueil, et la visite guidée commence par-dessus.
      expect(container.read(tutorialProvider), isNotNull);
      expect(find.byKey(const ValueKey('tutorial-bubble')), findsOneWidget);
      container.read(tutorialProvider.notifier).stop();
      await _settle(tester);
      expect(container.read(settingsProvider).setupDone, isTrue);
      expect(find.byType(OnboardingPage), findsNothing);
    });
  }

  testWidgets('« Retour » revient à l’étape précédente', (tester) async {
    await _pumpApp(tester);
    await _tapText(tester, 'Commencer');
    await _tapText(tester, 'Suivant');
    expect(find.text('Votre équipe'), findsOneWidget);

    await _tapText(tester, 'Retour');

    expect(find.text('Connexion'), findsOneWidget);
  });

  testWidgets('sans réseau : le QR code, et on peut passer', (tester) async {
    await _pumpApp(tester, wifi: WifiState.hotspot);
    await _tapText(tester, 'Commencer');

    expect(find.byKey(const ValueKey('wifi-qr')), findsOneWidget);
    await _tapText(tester, 'Plus tard');

    expect(find.text('Votre équipe'), findsOneWidget);
  });

  testWidgets('box déjà réglée : directement le carrousel', (tester) async {
    await _pumpApp(tester, settings: const Settings());

    expect(find.byType(OnboardingPage), findsNothing);
  });
}
