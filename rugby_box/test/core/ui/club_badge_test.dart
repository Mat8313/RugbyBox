import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/logos/team_logos.dart';
import 'package:rugby_box/core/ui/club_badge.dart';

/// Un PNG d'un pixel.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

const _toulon = Team(id: '25986', name: 'RC Toulon', shortName: 'RCT');

Future<void> _pump(WidgetTester tester, List<Object> overrides) =>
    tester.pumpWidget(
      ProviderScope(
        overrides: overrides.cast(),
        child: const MaterialApp(home: Center(child: ClubBadge(_toulon))),
      ),
    );

void main() {
  testWidgets('sans écusson : la pastille et le sigle', (tester) async {
    await _pump(tester, []);
    await tester.pump();

    expect(find.text('RCT'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('avec écusson : l’image, à la taille de la pastille', (
    tester,
  ) async {
    await _pump(tester, [
      teamLogoProvider('25986').overrideWith((ref) async => _png),
    ]);
    await tester.pump();

    expect(find.byKey(const ValueKey('logo-25986')), findsOneWidget);
    expect(find.text('RCT'), findsNothing);
    expect(tester.getSize(find.byType(ClubBadge)), const Size(48, 48));
  });
}
