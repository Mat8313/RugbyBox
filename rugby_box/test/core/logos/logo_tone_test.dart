import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/logos/logo_tone.dart';
import 'package:rugby_box/core/logos/team_logos.dart';

/// Des pixels RGBA, chacun `(r, g, b, a)`.
Uint8List _rgba(List<(int, int, int, int)> pixels) => Uint8List.fromList([
  for (final (r, g, b, a) in pixels) ...[r, g, b, a],
]);

/// Un PNG de 4 × 4 d'une seule couleur, fabriqué par le moteur.
Future<Uint8List> _png(ui.Color color) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
      .drawRect(const ui.Rect.fromLTWH(0, 0, 4, 4), ui.Paint()..color = color);
  final image = await recorder.endRecording().toImage(4, 4);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  group('isDarkLogo', () {
    test('noir ou bleu nuit : sombre', () {
      expect(isDarkLogo(_rgba([(0, 0, 0, 255)])), isTrue);
      expect(isDarkLogo(_rgba([(11, 31, 63, 255)])), isTrue);
    });

    test('blanc, jaune ou rouge vif : pas sombre', () {
      expect(isDarkLogo(_rgba([(255, 255, 255, 255)])), isFalse);
      expect(isDarkLogo(_rgba([(255, 210, 0, 255)])), isFalse);
      expect(isDarkLogo(_rgba([(220, 30, 40, 255)])), isFalse);
    });

    test('les pixels transparents ne comptent pas', () {
      expect(
        isDarkLogo(
          _rgba([(255, 255, 255, 0), (255, 255, 255, 0), (0, 0, 0, 255)]),
        ),
        isTrue,
      );
      expect(
        isDarkLogo(_rgba([(0, 0, 0, 0), (0, 0, 0, 0), (255, 255, 255, 255)])),
        isFalse,
      );
    });

    test('un logo surtout sombre avec un peu de couleur : sombre', () {
      expect(
        isDarkLogo(
          _rgba([
            (0, 0, 0, 255),
            (0, 0, 0, 255),
            (0, 0, 0, 255),
            (220, 30, 40, 255),
          ]),
        ),
        isTrue,
      );
    });

    test('un tiers sombre : pas sombre ; la moitié : sombre', () {
      expect(
        isDarkLogo(
          _rgba([(0, 0, 0, 255), (255, 255, 255, 255), (255, 255, 255, 255)]),
        ),
        isFalse,
      );
      // La moitié noire disparaîtrait dans le fond.
      expect(isDarkLogo(_rgba([(0, 0, 0, 255), (255, 255, 255, 255)])), isTrue);
    });

    test('le rouge se voit sur le noir, le bleu marine non', () {
      expect(isDarkLogo(_rgba([(200, 0, 0, 255)])), isFalse);
      expect(isDarkLogo(_rgba([(0, 40, 110, 255)])), isTrue);
    });

    test('chaque canal a son poids : vert et bleu comptent', () {
      // Luminance ≈ 0,14, juste au-dessus du seuil (0,1) : le bleu fait
      // la différence.
      expect(isDarkLogo(_rgba([(0, 85, 255, 100)])), isFalse);
      expect(isDarkLogo(_rgba([(0, 200, 0, 255)])), isFalse);
    });

    test('un pixel incomplet en fin de tampon est ignoré', () {
      expect(
        isDarkLogo(Uint8List.fromList([0, 0, 0, 255, 255, 255, 255])),
        isTrue,
      );
    });

    test('un rouge ou un vert foncé se perd, juste sous le seuil', () {
      // Luminances ≈ 0,097 et 0,091 : la pente de chaque canal compte.
      expect(isDarkLogo(_rgba([(180, 0, 0, 255)])), isTrue);
      expect(isDarkLogo(_rgba([(0, 100, 0, 255)])), isTrue);
    });

    test('40 % pile de sombre : sombre', () {
      expect(
        isDarkLogo(
          _rgba([
            (0, 0, 0, 255),
            (0, 0, 0, 255),
            (255, 255, 255, 255),
            (255, 255, 255, 255),
            (255, 255, 255, 255),
          ]),
        ),
        isTrue,
      );
    });

    test('rien de visible : pas sombre', () {
      expect(isDarkLogo(Uint8List(0)), isFalse);
      expect(isDarkLogo(_rgba([(0, 0, 0, 0)])), isFalse);
    });

    test('un pixel à moitié transparent compte à moitié', () {
      // Un noir peu opaque contre un blanc plein : 28 % de sombre, pas 50 %.
      expect(
        isDarkLogo(_rgba([(0, 0, 0, 100), (255, 255, 255, 255)])),
        isFalse,
      );
      expect(isDarkLogo(_rgba([(0, 0, 0, 255), (255, 255, 255, 60)])), isTrue);
    });
  });

  group('logoIsDark', () {
    testWidgets('décode le PNG', (tester) async {
      final (dark, light) = (await tester.runAsync(
        () async => (
          await logoIsDark(await _png(const ui.Color(0xFF0B1F3F))),
          await logoIsDark(await _png(const ui.Color(0xFFFFFFFF))),
        ),
      ))!;

      expect(dark, isTrue);
      expect(light, isFalse);
    });

    testWidgets('des octets illisibles : pas sombre', (tester) async {
      final dark = await tester.runAsync(
        () => logoIsDark(Uint8List.fromList([1, 2, 3])),
      );

      expect(dark, isFalse);
    });
  });

  group('teamLogoIsDarkProvider', () {
    testWidgets('mesure l’écusson de l’équipe', (tester) async {
      final png = (await tester.runAsync(
        () => _png(const ui.Color(0xFF000000)),
      ))!;
      final container = ProviderContainer.test(
        overrides: [teamLogoProvider('1').overrideWith((ref) async => png)],
      );

      final dark = await tester.runAsync(
        () => container.read(teamLogoIsDarkProvider('1').future),
      );

      expect(dark, isTrue);
    });

    testWidgets('sans écusson : pas sombre', (tester) async {
      final container = ProviderContainer.test(
        overrides: [teamLogoProvider('1').overrideWith((ref) async => null)],
      );

      final dark = await tester.runAsync(
        () => container.read(teamLogoIsDarkProvider('1').future),
      );

      expect(dark, isFalse);
    });
  });
}
