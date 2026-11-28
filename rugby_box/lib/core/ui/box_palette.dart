import 'package:flutter/material.dart';

/// Les couleurs de l'interface, rangées dans le thème Flutter.
///
/// Trois ambiances : [day], [night], et [fire] quand le favori joue en
/// direct (l'écran « s'embrase » à ses couleurs).
///
/// C'est une `ThemeExtension` : `AnimatedTheme` sait passer d'une palette à
/// l'autre en fondu, couleur par couleur, grâce à [lerp]. Le fond et le
/// texte changent donc ensemble, sans moment illisible.
@immutable
class BoxPalette extends ThemeExtension<BoxPalette> {
  const BoxPalette({
    required this.background,
    required this.foreground,
    required this.muted,
    required this.tile,
    required this.live,
    required this.card,
    required this.line,
    this.glow,
  });

  /// Fond de l'écran.
  final Color background;

  /// Texte principal et chiffres.
  final Color foreground;

  /// Texte secondaire (étiquettes, détails).
  final Color muted;

  /// Fond des tuiles.
  final Color tile;

  /// Point et texte « en direct ».
  final Color live;

  /// Fond translucide des cartes des pages Journée et Classement.
  final Color card;

  /// Séparateurs entre les lignes.
  final Color line;

  /// Couleur de la lueur du mode direct, `null` hors de ce mode.
  final Color? glow;

  static const day = BoxPalette(
    background: Color(0xFFFFFFFF),
    foreground: Color(0xFF000000),
    muted: Color(0xFF86868B),
    tile: Color(0xFFF5F5F7),
    live: Color(0xFFFF3B30),
    card: Color(0xA6FFFFFF),
    line: Color(0x0F000000),
  );

  static const night = BoxPalette(
    background: Color(0xFF000000),
    foreground: Color(0xFFFFFFFF),
    muted: Color(0xFF86868B),
    tile: Color(0xFF1C1C1E),
    live: Color(0xFFFF453A),
    card: Color(0x992C2C30),
    line: Color(0x17FFFFFF),
  );

  /// Le mode direct : toujours sur fond noir, de jour comme de nuit, avec une
  /// lueur [glowColor] qui monte du bas de l'écran.
  static BoxPalette fire(Color glowColor) => BoxPalette(
    background: const Color(0xFF000000),
    foreground: const Color(0xFFFFFFFF),
    muted: const Color(0x99FFFFFF),
    tile: const Color(0x14FFFFFF),
    live: const Color(0xFFFFFFFF),
    card: const Color(0x14FFFFFF),
    line: const Color(0x17FFFFFF),
    glow: glowColor,
  );

  static BoxPalette of(BuildContext context) =>
      Theme.of(context).extension<BoxPalette>() ?? night;

  @override
  BoxPalette copyWith({
    Color? background,
    Color? foreground,
    Color? muted,
    Color? tile,
    Color? live,
    Color? card,
    Color? line,
    Color? glow,
  }) => BoxPalette(
    background: background ?? this.background,
    foreground: foreground ?? this.foreground,
    muted: muted ?? this.muted,
    tile: tile ?? this.tile,
    live: live ?? this.live,
    card: card ?? this.card,
    line: line ?? this.line,
    glow: glow ?? this.glow,
  );

  @override
  BoxPalette lerp(BoxPalette? other, double t) {
    if (other == null) return this;
    return BoxPalette(
      background: Color.lerp(background, other.background, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      tile: Color.lerp(tile, other.tile, t)!,
      live: Color.lerp(live, other.live, t)!,
      card: Color.lerp(card, other.card, t)!,
      line: Color.lerp(line, other.line, t)!,
      // Une lueur absente vaut « transparente » : elle apparaît en fondu.
      glow: Color.lerp(glow, other.glow, t),
    );
  }
}
