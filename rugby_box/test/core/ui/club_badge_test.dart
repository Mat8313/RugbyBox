import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/logos/logo_tone.dart';
import 'package:rugby_box/core/logos/team_logos.dart';
import 'package:rugby_box/core/ui/club_badge.dart';

/// Un PNG d'un pixel.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

const _toulon = Team(id: '25986', name: 'RC Toulon', shortName: 'RCT');

Future<void> _pump(
  WidgetTester tester,
  List<Object> overrides, {
  Brightness brightness = Brightness.light,
}) => tester.pumpWidget(
  ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: const Center(child: ClubBadge(_toulon)),
    ),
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

  group('sur fond sombre', () {
    List<Object> logo({required bool dark}) => [
      teamLogoProvider('25986').overrideWith((ref) async => _png),
      teamLogoIsDarkProvider('25986').overrideWith((ref) async => dark),
    ];

    testWidgets('un écusson sombre repose sur un jeton clair', (tester) async {
      await _pump(tester, logo(dark: true), brightness: Brightness.dark);
      // L'écusson, puis sa mesure : deux futurs.
      await tester.pump();
      await tester.pump();

      final backing = find.byKey(const ValueKey('logo-backing-25986'));
      expect(backing, findsOneWidget);
      final decoration =
          tester.widget<Container>(backing).decoration! as BoxDecoration;
      expect(decoration.shape, BoxShape.circle);
      expect(decoration.color!.computeLuminance(), greaterThan(0.5));
      expect(tester.getSize(backing), const Size(48, 48));
      final image = tester.getSize(find.byKey(const ValueKey('logo-25986')));
      expect(image.width, lessThan(48));
    });

    testWidgets('un écusson clair ou coloré reste tel quel', (tester) async {
      await _pump(tester, logo(dark: false), brightness: Brightness.dark);
      await tester.pump();

      expect(find.byKey(const ValueKey('logo-backing-25986')), findsNothing);
      expect(
        tester.getSize(find.byKey(const ValueKey('logo-25986'))),
        const Size(48, 48),
      );
    });

    testWidgets('sur fond clair, jamais de jeton', (tester) async {
      await _pump(tester, logo(dark: true));
      await tester.pump();

      expect(find.byKey(const ValueKey('logo-backing-25986')), findsNothing);
    });
  });
}
