import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/competitions.dart';
import '../../../core/data/espn/espn_team_names.dart';
import '../../../core/time/clock_sync.dart';
import '../../favorite/presentation/favorite_providers.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../../match/presentation/match_providers.dart';
import '../../settings/domain/carousel_settings.dart';
import '../../settings/domain/settings.dart';
import '../../settings/presentation/settings_notifier.dart';
import '../data/demo_espn_data_source.dart';
import '../domain/tutorial_script.dart';

/// Le `Navigator` de l'app : la visite revient à l'accueil quand elle
/// s'arrête, d'où qu'elle soit.
final tutorialNavigatorKey = GlobalKey<NavigatorState>();

/// Une visite en cours : l'étape, et les réglages du carrousel d'avant, à
/// remettre à la fin (la visite les essaie, puis les annule).
typedef TutorialRun = ({int step, CarouselSettings carousel, LiveLock lock});

/// La visite guidée, `null` quand elle ne tourne pas.
///
/// Pendant la visite, l'app lit les données de démo ([demoDataSourceProvider])
/// et le carrousel ne tourne plus tout seul. Chaque geste est signalé par
/// [TutorialNotifier.report] ; l'étape avance quand c'est celui qu'elle
/// attend.
final tutorialProvider = NotifierProvider<TutorialNotifier, TutorialRun?>(
  TutorialNotifier.new,
);

class TutorialNotifier extends Notifier<TutorialRun?> {
  @override
  TutorialRun? build() {
    // Les essais dans les réglages du carrousel : comparés avant / après,
    // sans toucher à l'écran des réglages.
    ref.listen(settingsProvider, (previous, next) {
      if (previous == null) return;
      final before = previous.carousel;
      final after = next.carousel;
      if (before.home != after.home) report(TutorialAction.carouselHome);
      if (!_sameSet(before.hidden, after.hidden)) {
        report(TutorialAction.carouselVisible);
      }
      if (!_sameList(before.order, after.order)) {
        report(TutorialAction.carouselMoved);
      }
      if (before.intervalSeconds != after.intervalSeconds) {
        report(TutorialAction.carouselInterval);
      }
      if (previous.liveLock != next.liveLock) {
        report(TutorialAction.liveLock);
      }
    });
    return null;
  }

  /// Lance la visite : carrousel par défaut, données de démo.
  void start() {
    if (state != null) return;
    final settings = ref.read(settingsProvider);
    state = (step: 0, carousel: settings.carousel, lock: settings.liveLock);
    ref.read(settingsProvider.notifier).setCarousel(const CarouselSettings());
  }

  /// Signale un geste : l'étape avance si c'est celui qu'elle attend.
  void report(TutorialAction action, [String? detail]) {
    final run = state;
    if (run == null) return;
    final step = ref.read(tutorialScriptProvider)[run.step];
    if (step.accepts(action, detail)) _advance();
  }

  /// Le bouton de la bulle : la fin de la visite, ou l'étape suivante.
  ///
  /// L'essai de la démo est marqué avant, par [pressTutorialButton] : la
  /// visite ne lit pas la source de démo, qui dépend d'elle (cycle).
  void pressButton() {
    final run = state;
    if (run == null) return;
    if (ref.read(tutorialScriptProvider)[run.step].effect ==
        TutorialEffect.finish) {
      stop();
      return;
    }
    report(TutorialAction.bubbleButton);
  }

  /// Arrête la visite (finie ou passée) : réglages du carrousel d'avant,
  /// vraies données, retour à l'accueil.
  void stop() {
    final run = state;
    if (run == null) return;
    state = null;
    final settings = ref.read(settingsProvider.notifier);
    settings.setCarousel(run.carousel);
    if (ref.read(settingsProvider).liveLock != run.lock) {
      settings.setLiveLock(run.lock);
    }
    tutorialNavigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  void _advance() {
    final run = state!;
    final last = ref.read(tutorialScriptProvider).length - 1;
    state = (
      step: run.step < last ? run.step + 1 : last,
      carousel: run.carousel,
      lock: run.lock,
    );
  }

  static bool _sameSet(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  static bool _sameList(List<String> a, List<String> b) =>
      a.length == b.length &&
      [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((same) => same);
}

/// L'adversaire du favori dans la démo : le premier autre club de la table.
String demoOpponentId(String favoriteId) =>
    espnTeamNames.keys.firstWhere((id) => id != favoriteId);

/// Les étapes de la visite, aux noms du favori et de son adversaire.
final tutorialScriptProvider = Provider<List<TutorialStep>>((ref) {
  final favoriteId = ref.watch(favoriteTeamIdProvider);
  return tutorialScript(
    club: espnTeamNames[favoriteId]?.name ?? 'Votre équipe',
    opponent: espnTeamNames[demoOpponentId(favoriteId)]!.name,
    standingsPage: CarouselPageIds.standings(top14.id),
  );
});

/// L'étape en cours, `null` hors visite.
final tutorialStepProvider = Provider<TutorialStep?>((ref) {
  final step = ref.watch(tutorialProvider.select((run) => run?.step));
  return step == null ? null : ref.watch(tutorialScriptProvider)[step];
});

/// Les données de démo de la visite en cours (`null` hors visite). Une
/// démo neuve à chaque visite : le score repart de zéro.
final demoDataSourceProvider = Provider<DemoEspnDataSource?>((ref) {
  final running = ref.watch(tutorialProvider.select((run) => run != null));
  if (!running) return null;
  return DemoEspnDataSource(
    favoriteId: ref.read(favoriteTeamIdProvider),
    now: ref.read(clockProvider),
  );
});

/// Le bouton de la bulle, depuis un widget : l'essai de la démo d'abord
/// s'il le faut (matchs et résumés relus), puis la visite avance.
void pressTutorialButton(WidgetRef ref) {
  if (ref.read(tutorialStepProvider)?.effect == TutorialEffect.scoreTry) {
    ref.read(demoDataSourceProvider)?.scoreTry();
    ref.invalidate(matchesProvider);
    ref.invalidate(matchSummaryProvider);
  }
  ref.read(tutorialProvider.notifier).pressButton();
}

/// Signale un geste à la visite depuis un widget (rien hors visite).
void reportTutorial(
  BuildContext context,
  TutorialAction action, [
  String? detail,
]) => ProviderScope.containerOf(
  context,
  listen: false,
).read(tutorialProvider.notifier).report(action, detail);

/// L'observateur des routes de l'app, branché sur la visite.
final tutorialRouteObserverProvider = Provider<TutorialRouteObserver>(
  (ref) => TutorialRouteObserver(
    (action, detail) =>
        ref.read(tutorialProvider.notifier).report(action, detail),
  ),
);

/// Signale à la visite les pages qui s'ouvrent et se ferment, par le nom
/// de leur route (`RouteSettings.name`).
class TutorialRouteObserver extends NavigatorObserver {
  TutorialRouteObserver(this._report);

  final void Function(TutorialAction action, String? detail) _report;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name;
    if (name != null) _report(TutorialAction.pageOpened, name);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name;
    if (name != null) _report(TutorialAction.pageClosed, name);
  }
}
