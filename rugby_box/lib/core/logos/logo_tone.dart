import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'team_logos.dart';

/// Luminance relative (WCAG) sous laquelle un pixel a moins de 3:1 de
/// contraste avec le noir : il se perd dans le fond de la box. Le rouge
/// vif reste au-dessus, le bleu marine passe en dessous.
const lowContrastLuminance = 0.1;

/// Part de l'écusson (en surface visible) peu contrastée à partir de
/// laquelle il lui faut un jeton clair. Mesuré sur les vrais écussons :
/// Glasgow 43 %, Toulon 32 %.
const darkShareThreshold = 0.4;

/// Vrai si l'écusson en pixels RGBA (non prémultipliés) [rgba] est
/// surtout sombre sur fond noir.
///
/// Chaque pixel pèse son opacité : le fond transparent ne compte pas.
/// Rien de visible : faux.
bool isDarkLogo(Uint8List rgba) {
  var dark = 0.0;
  var weight = 0.0;
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    final alpha = rgba[i + 3] / 255;
    final luminance =
        0.2126 * _linear(rgba[i]) +
        0.7152 * _linear(rgba[i + 1]) +
        0.0722 * _linear(rgba[i + 2]);
    if (luminance < lowContrastLuminance) dark += alpha;
    weight += alpha;
  }
  return weight > 0 && dark / weight >= darkShareThreshold;
}

/// Une composante sRGB (0-255) en lumière linéaire (0-1), selon la WCAG.
double _linear(int channel) {
  final c = channel / 255;
  return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4).toDouble();
}

/// Décode le PNG [png] en tout petit (24 px suffisent pour une moyenne)
/// et dit s'il est sombre. Un PNG illisible : faux.
Future<bool> logoIsDark(Uint8List png) async {
  try {
    final codec = await ui.instantiateImageCodec(png, targetWidth: 24);
    final frame = await codec.getNextFrame();
    // Non prémultiplié : les bords semi-transparents gardent leur couleur.
    final data = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    frame.image.dispose();
    codec.dispose();
    return data != null && isDarkLogo(data.buffer.asUint8List());
  } on Exception {
    return false;
  }
}

/// Vrai si l'écusson de l'équipe est sombre : sur fond noir, il lui faut
/// un jeton clair. Sans écusson : faux.
final teamLogoIsDarkProvider = FutureProvider.family<bool, String>((
  ref,
  teamId,
) async {
  final png = await ref.watch(teamLogoProvider(teamId).future);
  return png != null && await logoIsDark(png);
});
