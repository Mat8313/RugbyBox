import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/stale_data.dart';
import 'package:rugby_box/app/stale_data_badge.dart';
import 'package:rugby_box/core/time/clock_sync.dart';

void main() {
  final since = DateTime.utc(2026, 12, 14, 12);

  Future<void> pump(
    WidgetTester tester, {
    required DateTime? staleSince,
    required DateTime Function() now,
  }) => tester.pumpWidget(
    ProviderScope(
      overrides: [
        staleSinceProvider.overrideWithValue(staleSince),
        clockProvider.overrideWithValue(now),
      ],
      child: const MaterialApp(home: Scaffold(body: StaleDataBadge())),
    ),
  );

  testWidgets('rien quand les données sont fraîches', (tester) async {
    await pump(tester, staleSince: null, now: () => since);

    expect(find.textContaining('Hors ligne'), findsNothing);
  });

  testWidgets("dit l'âge des données, et le fait vieillir", (tester) async {
    var now = since.add(const Duration(minutes: 12));
    await pump(tester, staleSince: since, now: () => now);

    expect(find.text('Hors ligne · mis à jour il y a 12 min'), findsOneWidget);

    now = since.add(const Duration(minutes: 13));
    await tester.pump(const Duration(seconds: 30));

    expect(find.text('Hors ligne · mis à jour il y a 13 min'), findsOneWidget);
  });
}
