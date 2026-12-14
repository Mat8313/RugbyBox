import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/data/competitions.dart';
import '../core/display/backlight.dart';
import '../core/domain/competition.dart';
import '../core/network/wifi_setup.dart';
import '../core/network/wifi_state.dart';
import '../core/ui/app_colors.dart';
import '../core/ui/box_palette.dart';
import '../core/ui/vision_page.dart';
import '../features/celebration/presentation/try_celebration.dart';
import '../features/favorite/presentation/favorite_page.dart';
import '../features/favorite/presentation/favorite_providers.dart';
import '../features/fixtures/presentation/matches_screen.dart';
import '../features/live/presentation/live_page.dart';
import '../features/multiplex/presentation/multiplex_page.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/settings/domain/carousel_settings.dart';
import '../features/settings/domain/settings.dart';
import '../features/settings/presentation/settings_notifier.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/standings/presentation/standings_notifier.dart';
import '../features/standings/presentation/standings_screen.dart';
import '../features/tutorial/domain/tutorial_script.dart';
import '../features/tutorial/presentation/tutorial_anchor.dart';
import '../features/tutorial/presentation/tutorial_notifier.dart';
import '../features/tutorial/presentation/tutorial_overlay.dart';
import '../features/wifi/presentation/wifi_setup_page.dart';
import 'carousel_pages.dart';
import 'day_night.dart';
import 'home_carousel.dart';
import 'live_lock.dart';
import 'screen_power.dart';
import 'splash.dart';
import 'splash_page.dart';
import 'stale_data_badge.dart';
import 'touch_scroll_behavior.dart';

/// Quarts de tour appliqués en portrait. flutter-pi est lancé avec `-r 90`
/// (paysage) ; c'est l'app qui tourne l'image pour le portrait, sans
/// redémarrage. 1 = un quart de tour vers la droite : la prise USB-C est
/// alors en bas à gauche, comme le prévoit le boîtier (avec 3, l'image était
/// la tête en bas, prise en haut à droite ; vu sur la box le 14/12).
const portraitQuarterTurns = 1;

/// Racine de l'interface : le carrousel des pages, au thème du jour ou de
/// la nuit.
class RugbyBoxApp extends ConsumerWidget {
  const RugbyBoxApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = ref.watch(brightnessProvider);
    final isDark = brightness == Brightness.dark;
    final palette = isDark ? BoxPalette.night : BoxPalette.day;
    final config = ref.watch(appConfigProvider);
    final orientation = ref.watch(
      settingsProvider.select((settings) => settings.orientation),
    );

    return MaterialApp(
      title: 'RugbyBox',
      navigatorKey: tutorialNavigatorKey,
      navigatorObservers: [ref.watch(tutorialRouteObserverProvider)],
      scrollBehavior: const TouchScrollBehavior(),
      debugShowCheckedModeBanner: false,
      // `MaterialApp` passe d'un thème à l'autre en fondu, palette comprise.
      themeAnimationDuration: const Duration(milliseconds: 700),
      theme: ThemeData(
        brightness: brightness,
        fontFamily: 'Inter',
        scaffoldBackgroundColor: palette.background,
        colorScheme: isDark
            ? const ColorScheme.dark(
                primary: AppColors.highlight,
                surface: AppColors.surface,
              )
            : const ColorScheme.light(primary: AppColors.highlight),
        extensions: [palette],
      ),
      // Autour de toutes les pages (réglages compris) : le tactile suit la
      // rotation, Flutter retourne aussi les coordonnées des appuis.
      builder: (context, child) => _ScreenPower(
        child: RotatedBox(
          key: const ValueKey('orientation'),
          quarterTurns: orientation == ScreenOrientation.portrait
              ? portraitQuarterTurns
              : 0,
          // La visite guidée au-dessus de toutes les pages.
          child: Stack(
            children: [
              ?child,
              const Positioned.fill(child: TutorialOverlay()),
            ],
          ),
        ),
      ),
      home: _Startup(child: _Home(showMockTag: config.useMockData)),
    );
  }
}

/// Allume ou éteint le rétroéclairage selon [screenOnProvider], dès le
/// démarrage (une app relancée en journée rallume un écran resté éteint),
/// et rallume l'écran au moindre appui, sans gêner les gestes.
class _ScreenPower extends ConsumerStatefulWidget {
  const _ScreenPower({required this.child});

  final Widget child;

  @override
  ConsumerState<_ScreenPower> createState() => _ScreenPowerState();
}

class _ScreenPowerState extends ConsumerState<_ScreenPower> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(
      screenOnProvider,
      (_, on) => ref.read(backlightProvider).setOn(on),
      fireImmediately: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => ref.read(screenOnProvider.notifier).wake(),
      child: widget.child,
    );
  }
}

/// L'écran de marque, puis l'accueil, en fondu.
class _Startup extends ConsumerWidget {
  const _Startup({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final splash = ref.watch(splashVisibleProvider);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 600),
      child: splash
          ? const Scaffold(key: ValueKey('splash'), body: SplashPage())
          : child,
    );
  }
}

/// L'écran d'accueil. Un appui long n'importe où ouvre les réglages : caché
/// pour ne pas encombrer, mais facile à expliquer à qui reçoit la box.
///
/// Les pages sont un état dérivé : le Multiplex n'y entre que pendant un
/// créneau en direct, le classement d'une coupe que pendant ses matchs.
class _Home extends ConsumerWidget {
  const _Home({required this.showMockTag});

  final bool showMockTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Premier démarrage : le parcours d'abord, Wi-Fi compris.
    if (!ref.watch(settingsProvider.select((s) => s.setupDone))) {
      return const Scaffold(body: OnboardingPage());
    }

    final pages = ref.watch(carouselPagesProvider);
    final carousel = ref.watch(settingsProvider.select((s) => s.carousel));
    final competitions = {
      for (final competition in ref.watch(standingsCompetitionsProvider))
        CarouselPageIds.standings(competition.id): competition,
    };
    // Une poule par durée de page ; 12 s si la rotation est arrêtée.
    final poolInterval = carousel.interval ?? const Duration(seconds: 12);
    final wifi = ref.watch(wifiStateProvider).value ?? WifiState.unknown;
    // Sans réseau, rien d'autre à montrer : d'abord connecter la box. Pas
    // d'appui long ici, les réglages attendront.
    if (wifi.needsSetup && ref.watch(wifiSetupVisibleProvider)) {
      return Scaffold(body: WifiSetupPage(state: wifi));
    }

    // Pendant la visite : rien ne défile tout seul, et le carrousel repart
    // de la page d'accueil au début et à la fin (nouvelle clé).
    final touring = ref.watch(tutorialProvider.select((run) => run != null));

    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: () => openSettings(context),
        child: Stack(
          children: [
            HomeCarousel(
              key: ValueKey('carousel-touring-$touring'),
              interval: carousel.interval,
              homeIndex: carouselHomeIndex(pages, carousel),
              slots: ref.watch(carouselSlotsProvider),
              frozen: touring,
              lockedIndex: touring
                  ? null
                  : lockedPageIndex(ref.watch(lockedPageProvider), pages),
              onPageShown: (index) => ref
                  .read(tutorialProvider.notifier)
                  .report(TutorialAction.pageShown, pages[index]),
              pages: [
                for (final id in pages)
                  switch (id) {
                    CarouselPageIds.favorite => const TutorialAnchor(
                      id: 'favorite-page',
                      child: FavoritePage(),
                    ),
                    CarouselPageIds.multiplex => const _MultiplexThemedPage(),
                    CarouselPageIds.live => _ThemedPage(
                      title: 'Direct',
                      child: LivePage(interval: poolInterval),
                    ),
                    CarouselPageIds.matches => const _MatchesPage(),
                    _ => _StandingsPage(
                      competition: competitions[id]!,
                      poolInterval: poolInterval,
                    ),
                  },
              ],
            ),
            if (showMockTag)
              const Positioned(left: 10, bottom: 6, child: _MockDataTag()),
            // En bas à droite, à l'écart des points du carrousel.
            const Positioned(right: 10, bottom: 6, child: StaleDataBadge()),
            // Au-dessus de tout : l'animation quand le favori marque.
            const Positioned.fill(child: CelebrationLayer()),
          ],
        ),
      ),
    );
  }
}

/// Une page « Vision », teintée aux couleurs du favori.
class _ThemedPage extends ConsumerWidget {
  const _ThemedPage({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return VisionPage(
      title: title,
      accent: ref.watch(favoriteAccentProvider),
      child: child,
    );
  }
}

/// Le Multiplex, au cadre des pages Vision.
class _MultiplexThemedPage extends StatelessWidget {
  const _MultiplexThemedPage();

  @override
  Widget build(BuildContext context) {
    return const _ThemedPage(title: 'Multiplex', child: MultiplexPage());
  }
}

/// Le classement d'une compétition. Le Top 14 garde le titre court.
class _StandingsPage extends StatelessWidget {
  const _StandingsPage({required this.competition, required this.poolInterval});

  final Competition competition;
  final Duration poolInterval;

  @override
  Widget build(BuildContext context) {
    return _ThemedPage(
      title: competition == top14
          ? 'Classement'
          : 'Classement · ${competition.name}',
      child: StandingsScreen(
        competition: competition,
        poolInterval: poolInterval,
      ),
    );
  }
}

/// La page Journée : son titre change quand elle montre la prochaine
/// journée.
class _MatchesPage extends ConsumerWidget {
  const _MatchesPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _ThemedPage(
      title: ref.watch(matchesTitleProvider),
      child: const MatchesScreen(),
    );
  }
}

/// Rappel discret du mode « données fictives ».
class _MockDataTag extends StatelessWidget {
  const _MockDataTag();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Données fictives',
      style: TextStyle(color: Color(0x998E8E93), fontSize: 11),
    );
  }
}
