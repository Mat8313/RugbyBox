import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/rugby_box_app.dart';
import 'package:rugby_box/core/config/app_config.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/network/wifi_state.dart';
import 'package:rugby_box/core/time/clock_sync.dart';
import 'package:rugby_box/features/settings/domain/carousel_settings.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';
import 'package:rugby_box/features/tutorial/presentation/tutorial_anchor.dart';
import 'package:rugby_box/features/tutorial/presentation/tutorial_notifier.dart';

import '../../../support/memory_data_source.dart';

/// Samedi 13 décembre 2026, 16 h 02 à Paris.
final _now = DateTime.utc(2026, 12, 13, 15, 2);

/// Le favori de l'utilisateur : Toulouse. Son adversaire dans la démo : le
/// premier autre club de la table (Bayonne).
const _toulouse = '25922';
const _bayonne = '25912';

/// Les réglages du carrousel avant la visite, à retrouver après.
const _mine = CarouselSettings(
  intervalSeconds: 30,
  hidden: {'matches'},
  home: 'matches',
);

class _NoSummary implements EspnSummarySource {
  const _NoSummary();

  @override
  Future<EspnSummaryDto> fetchSummary(String leagueId, String eventId) async =>
      EspnSummaryDto.fromJson(const {});
}

Finder _anchor(String id) =>
    find.byWidgetPredicate((w) => w is TutorialAnchor && w.id == id);

void main() {
  for (final (name, size) in const [
    ('paysage', Size(853, 480)),
    ('portrait', Size(480, 853)),
  ]) {
    testWidgets('la visite complète, en $name : chaque geste fait avancer', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(useMockData: false),
          ),
          clockProvider.overrideWithValue(() => _now),
          espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
          espnSummarySourceProvider.overrideWithValue(const _NoSummary()),
          // Comme `bootstrap()` : la démo remplace ESPN pendant la visite.
          demoSourcesProvider.overrideWith((ref) {
            final demo = ref.watch(demoDataSourceProvider);
            return demo == null ? null : (data: demo, summary: demo);
          }),
          initialSettingsProvider.overrideWithValue(
            const Settings(
              favoriteTeamId: _toulouse,
              liveLock: LiveLock.off,
              carousel: _mine,
            ),
          ),
          wifiStateProvider.overrideWith(
            (ref) => Stream.value(WifiState.unknown),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RugbyBoxApp(),
        ),
      );

      int? step() => container.read(tutorialProvider)?.step;

      /// Laisse les données arriver, les pages glisser et la surcouche
      /// trouver sa cible (relue toutes les 120 ms).
      Future<void> settle() async {
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
      }

      /// Fait [gesture] à l'étape [at] : l'étape suivante doit venir.
      Future<void> doStep(int at, Future<void> Function() gesture) async {
        expect(step(), at, reason: 'avant l’étape $at');
        await gesture();
        await settle();
        expect(step(), at + 1, reason: 'après l’étape $at');
      }

      /// Un appui, sans faire défiler : c'est la surcouche qui amène la
      /// cible à l'écran (un appui hors de l'écran ferait échouer le test).
      Future<void> tap(Finder finder) async {
        expect(
          (Offset.zero & size).contains(tester.getRect(finder).center),
          isTrue,
          reason: 'cible hors de l’écran',
        );
        await tester.tap(finder);
      }

      Future<void> swipeLeft() =>
          tester.drag(find.byType(PageView), Offset(-size.width * 0.6, 0));
      container.read(tutorialProvider.notifier).start();
      await settle();

      // Bienvenue.
      await doStep(0, () => tap(find.text('C’est parti !')));
      // Le match du favori, ses onglets, la fiche d'en face.
      await doStep(1, () => tap(_anchor('favorite-page')));
      await doStep(2, () => tap(find.byKey(const ValueKey('tab-timeline'))));
      await doStep(3, () => tap(find.byKey(const ValueKey('tab-lineup'))));
      await doStep(4, () => tap(find.byKey(const ValueKey('switch-away'))));
      await doStep(5, () => tap(find.byKey(const ValueKey('tab-form'))));
      await doStep(
        6,
        () => tap(find.byKey(const ValueKey('header-team-$_bayonne'))),
      );
      await doStep(7, () => tap(find.byKey(const ValueKey('tab-matches'))));
      await doStep(8, () => tap(find.byTooltip('Retour')));
      await doStep(9, () => tap(find.byTooltip('Retour')));
      // Un essai : la vraie animation, fermée d'un appui.
      await doStep(10, () => tap(find.text('Marquer un essai')));
      await doStep(11, () => tester.tapAt(size.center(Offset.zero)));
      // Les pages.
      await doStep(12, swipeLeft);
      await doStep(13, () => tap(_anchor('multiplex-small')));
      await doStep(14, swipeLeft);
      await doStep(15, swipeLeft);
      await doStep(16, swipeLeft);
      // Les réglages.
      await doStep(
        17,
        () => tester.longPressAt(Offset(size.width / 2, size.height * 0.3)),
      );
      await doStep(18, () => tap(_anchor('settings-carousel')));
      await doStep(19, () => tap(find.byKey(const ValueKey('home-matches'))));
      await doStep(20, () => tap(find.byKey(const ValueKey('visible-live'))));
      await doStep(21, () => tap(find.byKey(const ValueKey('down-favorite'))));
      await doStep(22, () => tap(find.byKey(const ValueKey('interval-20'))));
      await doStep(23, () => tap(find.text('Les matchs')));
      await doStep(24, () => tap(find.byTooltip('Retour')));
      await doStep(25, () => tap(_anchor('settings-competitions')));
      // Les cases restent cochables pendant cette étape.
      final followed = container.read(settingsProvider).followedCompetitionIds;
      await tap(find.text('Champions Cup'));
      await settle();
      expect(
        container.read(settingsProvider).followedCompetitionIds,
        isNot(followed),
      );
      await doStep(26, () => tap(find.byTooltip('Retour')));
      // « Remise à zéro » est montrée, mais seul le bouton se touche.
      await tester.tap(find.text('Remise à zéro'), warnIfMissed: false);
      await settle();
      expect(step(), 27);
      expect(find.byType(AlertDialog), findsNothing);
      await doStep(27, () => tap(find.text('D’accord')));
      await doStep(28, () => tap(find.byTooltip('Fermer')));
      // La nuit.
      await doStep(29, () => tap(find.byKey(const ValueKey('tutorial-night'))));
      // Fin.
      expect(step(), 30);
      await tap(find.text('Terminer'));
      await settle();

      expect(container.read(tutorialProvider), isNull);
      final settings = container.read(settingsProvider);
      expect(settings.carousel, _mine);
      expect(settings.liveLock, LiveLock.off);
      expect(find.byKey(const ValueKey('tutorial-bubble')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('« Passer la visite » : tout redevient comme avant', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(853, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(useMockData: false),
        ),
        espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
        initialSettingsProvider.overrideWithValue(
          const Settings(carousel: _mine),
        ),
        wifiStateProvider.overrideWith(
          (ref) => Stream.value(WifiState.unknown),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const RugbyBoxApp(),
      ),
    );
    container.read(tutorialProvider.notifier).start();
    await tester.pump(const Duration(milliseconds: 300));
    expect(container.read(settingsProvider).carousel, const CarouselSettings());

    await tester.tap(find.text('Passer'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(container.read(tutorialProvider), isNull);
    expect(container.read(settingsProvider).carousel, _mine);
    expect(find.byKey(const ValueKey('tutorial-bubble')), findsNothing);
  });
}
