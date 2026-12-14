import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/home_carousel.dart';

const _interval = Duration(seconds: 12);
const _resume = Duration(seconds: 30);
const _margin = Duration(seconds: 5);

Widget _carousel({
  int? lockedIndex,
  Duration? interval = _interval,
  List<int>? slots,
  int homeIndex = 0,
}) => MaterialApp(
  home: HomeCarousel(
    interval: interval,
    resumeLockAfter: _resume,
    lockedIndex: lockedIndex,
    slots: slots,
    homeIndex: homeIndex,
    pages: [for (var i = 0; i < 3; i++) Center(child: Text('Page $i'))],
  ),
);

/// La page affichée (celle qui occupe l'écran à la fin de l'animation).
String _shown(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(find.textContaining('Page'))
      .map((t) => t.data!)
      .toSet();
  expect(texts, hasLength(1), reason: 'une seule page à l’écran');
  return texts.single;
}

Future<void> _wait(WidgetTester tester, Duration duration) async {
  await tester.pump(duration);
  await tester.pumpAndSettle();
}

void main() {
  group('CarouselHold', _holdTests);

  testWidgets('sans verrou, les pages défilent toutes seules', (tester) async {
    await tester.pumpWidget(_carousel());
    expect(_shown(tester), 'Page 0');

    await _wait(tester, _interval);
    expect(_shown(tester), 'Page 1');
  });

  testWidgets('un verrou va tout de suite sur sa page et y reste', (
    tester,
  ) async {
    await tester.pumpWidget(_carousel());
    await tester.pumpWidget(_carousel(lockedIndex: 2));
    await tester.pumpAndSettle();
    expect(_shown(tester), 'Page 2');

    await _wait(tester, _interval * 5);
    expect(_shown(tester), 'Page 2');
  });

  testWidgets('verrouillé dès le départ : commence sur sa page', (
    tester,
  ) async {
    await tester.pumpWidget(_carousel(lockedIndex: 1));
    await tester.pumpAndSettle();
    expect(_shown(tester), 'Page 1');
  });

  testWidgets('un glissement à la main est permis, puis le verrou revient', (
    tester,
  ) async {
    await tester.pumpWidget(_carousel(lockedIndex: 1));
    await tester.pumpAndSettle();

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(_shown(tester), 'Page 2');

    // Le compte à rebours part quand la page change, au milieu du geste.
    await _wait(tester, _resume - _margin);
    expect(_shown(tester), 'Page 2', reason: 'pas avant le délai');

    await _wait(tester, _margin);
    expect(_shown(tester), 'Page 1');
  });

  testWidgets('le verrou levé, le défilement reprend', (tester) async {
    await tester.pumpWidget(_carousel(lockedIndex: 1));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_carousel());

    await _wait(tester, _interval);
    expect(_shown(tester), 'Page 2');
  });

  group('personnalisation', () {
    testWidgets('une page de 3 créneaux reste 3 fois plus longtemps', (
      tester,
    ) async {
      await tester.pumpWidget(_carousel(slots: [3, 1, 1]));

      await _wait(tester, _interval * 2 + _margin);
      expect(_shown(tester), 'Page 0');

      await _wait(tester, _interval - _margin);
      expect(_shown(tester), 'Page 1');

      await _wait(tester, _interval);
      expect(_shown(tester), 'Page 2');
    });

    testWidgets('commence sur la page d’accueil', (tester) async {
      await tester.pumpWidget(_carousel(homeIndex: 2));
      await tester.pumpAndSettle();

      expect(_shown(tester), 'Page 2');
    });

    testWidgets('rotation arrêtée : la page ne bouge plus', (tester) async {
      await tester.pumpWidget(_carousel(interval: null));

      await _wait(tester, _interval * 10);
      expect(_shown(tester), 'Page 0');
    });

    testWidgets('rotation arrêtée : revient à l’accueil sans toucher', (
      tester,
    ) async {
      await tester.pumpWidget(_carousel(interval: null, homeIndex: 1));
      await tester.pumpAndSettle();
      expect(_shown(tester), 'Page 1');

      await tester.fling(find.text('Page 1'), const Offset(-400, 0), 1000);
      await tester.pumpAndSettle();
      expect(_shown(tester), 'Page 2');

      await _wait(tester, _resume + _margin);
      expect(_shown(tester), 'Page 1');
    });

    testWidgets('le verrou du direct passe avant l’accueil', (tester) async {
      await tester.pumpWidget(
        _carousel(interval: null, homeIndex: 1, lockedIndex: 2),
      );
      await tester.pumpAndSettle();

      expect(_shown(tester), 'Page 2');
    });
  });
}

void _holdTests() {
  Widget holdable() => MaterialApp(
    home: HomeCarousel(
      interval: _interval,
      resumeLockAfter: _resume,
      pages: [
        for (var i = 0; i < 3; i++)
          Builder(
            builder: (context) => Center(
              child: GestureDetector(
                onTap: () => const CarouselHold().dispatch(context),
                child: Text('Page $i'),
              ),
            ),
          ),
      ],
    ),
  );

  testWidgets('un appui dans une page la retient', (tester) async {
    await tester.pumpWidget(holdable());

    await tester.pump(_interval - _margin);
    await tester.tap(find.text('Page 0'));
    // Le tic d'origine serait passé : la page reste.
    await _wait(tester, _resume - _margin);
    expect(_shown(tester), 'Page 0');

    // Puis la rotation reprend.
    await _wait(tester, _margin * 2);
    expect(_shown(tester), 'Page 1');
  });
}
