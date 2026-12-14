import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/ui/carousel_hold.dart';
import 'package:rugby_box/core/ui/rotating_tabs.dart';

const _interval = Duration(seconds: 12);
const _pause = Duration(seconds: 30);
const _margin = Duration(seconds: 2);

void main() {
  late int holds;

  Future<void> pump(WidgetTester tester, {int count = 4, int start = 0}) {
    holds = 0;
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NotificationListener<CarouselHold>(
            onNotification: (_) {
              holds++;
              return true;
            },
            child: RotatingTabs(
              labels: [for (var i = 1; i <= count; i++) 'Poule $i'],
              start: start,
              interval: _interval,
              pauseAfterTap: _pause,
              builder: (index) => Text('Contenu ${index + 1}'),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> wait(WidgetTester tester, Duration duration) async {
    await tester.pump(duration);
    await tester.pumpAndSettle();
  }

  void expectShown(int n) {
    expect(find.text('Contenu $n'), findsOneWidget);
    expect(find.textContaining('Contenu'), findsOneWidget);
  }

  testWidgets('commence par [start], onglets visibles', (tester) async {
    await pump(tester, start: 2);

    expectShown(3);
    for (var i = 1; i <= 4; i++) {
      expect(find.text('Poule $i'), findsOneWidget);
    }
  });

  testWidgets('tourne tout seul, et reboucle', (tester) async {
    await pump(tester, start: 2);

    await wait(tester, _interval);
    expectShown(4);
    await wait(tester, _interval);
    expectShown(1);
  });

  testWidgets('un appui sur un onglet le montre tout de suite', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Poule 4'));
    await tester.pumpAndSettle();

    expectShown(4);
    expect(holds, 1, reason: 'le carrousel est prévenu');
  });

  testWidgets('après un appui, la rotation attend, puis reprend', (
    tester,
  ) async {
    await pump(tester);

    await tester.tap(find.text('Poule 4'));
    await wait(tester, _pause - _margin);
    expectShown(4);

    await wait(tester, _margin * 2);
    expectShown(1);
  });

  testWidgets('un seul groupe : ni onglet ni rotation', (tester) async {
    await pump(tester, count: 1);

    expect(find.text('Poule 1'), findsNothing);
    await wait(tester, _interval * 2);
    expectShown(1);
  });

  testWidgets('moins de groupes qu’avant : reste dans les limites', (
    tester,
  ) async {
    await pump(tester, start: 3);
    await pump(tester, count: 2, start: 3);
    await tester.pumpAndSettle(); // fin du fondu

    expect(find.textContaining('Contenu'), findsOneWidget);
  });
}
