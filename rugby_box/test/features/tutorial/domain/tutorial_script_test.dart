import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/features/tutorial/domain/tutorial_script.dart';

void main() {
  final script = tutorialScript(
    club: 'RC Toulon',
    opponent: 'Aviron Bayonnais',
    standingsPage: 'standings-270559',
  );

  group('TutorialStep.accepts', () {
    const anyPage = TutorialStep(text: 't', waitFor: TutorialAction.pageOpened);
    const matchPage = TutorialStep(
      text: 't',
      waitFor: TutorialAction.pageOpened,
      detail: TutorialPages.match,
    );

    test('sans détail attendu, toute action du bon type suffit', () {
      expect(anyPage.accepts(TutorialAction.pageOpened, 'team'), isTrue);
      expect(anyPage.accepts(TutorialAction.pageOpened, null), isTrue);
    });

    test('avec un détail, il doit être le bon', () {
      expect(matchPage.accepts(TutorialAction.pageOpened, 'match'), isTrue);
      expect(matchPage.accepts(TutorialAction.pageOpened, 'team'), isFalse);
      expect(matchPage.accepts(TutorialAction.pageOpened, null), isFalse);
    });

    test('une autre action ne compte pas, même avec le bon détail', () {
      expect(matchPage.accepts(TutorialAction.pageClosed, 'match'), isFalse);
      expect(anyPage.accepts(TutorialAction.pageClosed, null), isFalse);
    });

    test('valeurs par défaut : voile, pas de bouton, pas d’effet', () {
      expect(anyPage.dim, isTrue);
      expect(anyPage.night, isFalse);
      expect(anyPage.button, isNull);
      expect(anyPage.effect, TutorialEffect.none);
      expect(anyPage.target, isNull);
    });
  });

  group('TutorialStep.gesture', () {
    TutorialGesture gestureOf(TutorialAction action, [String? detail]) =>
        TutorialStep(text: 't', waitFor: action, detail: detail).gesture;

    test('changer de page : glisser', () {
      expect(
        gestureOf(TutorialAction.pageShown, 'live'),
        TutorialGesture.swipe,
      );
    });

    test('ouvrir les réglages : appui long ; une autre page : appui', () {
      expect(
        gestureOf(TutorialAction.pageOpened, TutorialPages.settings),
        TutorialGesture.longPress,
      );
      expect(
        gestureOf(TutorialAction.pageOpened, TutorialPages.match),
        TutorialGesture.tap,
      );
      expect(gestureOf(TutorialAction.pageOpened), TutorialGesture.tap);
    });

    test('l’animation d’essai et la nuit : pas de main', () {
      expect(gestureOf(TutorialAction.celebrationDone), TutorialGesture.none);
      expect(gestureOf(TutorialAction.screenWoken), TutorialGesture.none);
    });

    test('le reste : un appui', () {
      for (final action in [
        TutorialAction.bubbleButton,
        TutorialAction.matchTab,
        TutorialAction.pageClosed,
        TutorialAction.carouselHome,
      ]) {
        expect(gestureOf(action), TutorialGesture.tap, reason: action.name);
      }
    });
  });

  group('tutorialScript', () {
    test('commence par un bouton et finit par « Terminer »', () {
      expect(script.first.waitFor, TutorialAction.bubbleButton);
      expect(script.first.button, 'C’est parti !');
      expect(script.last.effect, TutorialEffect.finish);
      expect(script.last.button, 'Terminer');
    });

    test('des phrases courtes : 80 caractères au plus', () {
      for (final step in script) {
        expect(step.text.length, lessThanOrEqualTo(80), reason: step.text);
      }
    });

    test('les noms du favori et de son adversaire sont dans le texte', () {
      final texts = script.map((step) => step.text).join('\n');
      expect(texts, contains('RC Toulon'));
      expect(texts, contains('Aviron Bayonnais'));
      expect(script.map((step) => step.button), contains('Marquer un essai'));
    });

    test('un seul essai à faire marquer, puis son animation', () {
      final index = script.indexWhere(
        (step) => step.effect == TutorialEffect.scoreTry,
      );
      expect(
        script.where((step) => step.effect == TutorialEffect.scoreTry),
        hasLength(1),
      );
      expect(script[index + 1].waitFor, TutorialAction.celebrationDone);
    });

    test('la page du classement est attendue sous son id', () {
      expect(
        script.any(
          (step) =>
              step.waitFor == TutorialAction.pageShown &&
              step.detail == 'standings-270559',
        ),
        isTrue,
      );
    });

    test('les compétitions restent cochables avant le retour', () {
      final step = script.singleWhere(
        (step) =>
            step.waitFor == TutorialAction.pageClosed &&
            step.detail == TutorialPages.competitions,
      );
      expect(step.target, 'back');
      expect(step.dim, isFalse);
    });

    test('une seule étape de nuit, sans voile ni bouton', () {
      final nights = script.where((step) => step.night).toList();
      expect(nights, hasLength(1));
      expect(nights.single.waitFor, TutorialAction.screenWoken);
      expect(nights.single.button, isNull);
    });

    test('chaque étape à bouton attend le bouton, et seulement elles', () {
      for (final step in script) {
        expect(
          step.button != null,
          step.waitFor == TutorialAction.bubbleButton,
          reason: step.text,
        );
      }
    });

    test('les gestes libres (glisser, appui long, animation) ne voilent '
        'rien : sans cible ni bouton, le voile bloquerait tout l’écran', () {
      final free = script.where(
        (step) => step.target == null && step.button == null && !step.night,
      );
      expect(free.length, greaterThanOrEqualTo(6));
      for (final step in free) {
        expect(step.dim, isFalse, reason: step.text);
      }
    });
  });
}
