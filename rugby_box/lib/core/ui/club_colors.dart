import 'package:flutter/painting.dart';

/// Couleurs d'un club : la principale, et celle qui se lit dessus.
typedef ClubColors = ({Color primary, Color onPrimary});

/// Couleurs des clubs, par sigle (celui de `espnTeamNames`).
///
/// Table maison : ESPN ne donne pas de couleur pour tous les clubs.
const Map<String, ClubColors> clubColors = {
  'BAY': (primary: Color(0xFF5DB2E3), onPrimary: Color(0xFFFFFFFF)),
  'UBB': (primary: Color(0xFF5B1A3A), onPrimary: Color(0xFFFFFFFF)),
  'CAS': (primary: Color(0xFF005BAA), onPrimary: Color(0xFFFFFFFF)),
  'ASM': (primary: Color(0xFFFFD100), onPrimary: Color(0xFF003E7E)),
  'LAR': (primary: Color(0xFFFFD100), onPrimary: Color(0xFF111111)),
  'LOU': (primary: Color(0xFFFFFFFF), onPrimary: Color(0xFFC8102E)),
  'MHR': (primary: Color(0xFF0A2A66), onPrimary: Color(0xFFFFFFFF)),
  'PAU': (primary: Color(0xFF0B6B3A), onPrimary: Color(0xFFFFFFFF)),
  'USAP': (primary: Color(0xFFFFD100), onPrimary: Color(0xFFC8102E)),
  'RAC': (primary: Color(0xFF7EC8F0), onPrimary: Color(0xFF0A2A66)),
  'SFP': (primary: Color(0xFFE5007E), onPrimary: Color(0xFFFFFFFF)),
  'TLS': (primary: Color(0xFF111111), onPrimary: Color(0xFFE30613)),
  'RCT': (primary: Color(0xFFD2001E), onPrimary: Color(0xFFFFFFFF)),
  'VAN': (primary: Color(0xFF1D2C5B), onPrimary: Color(0xFFFFFFFF)),
};

/// Gris neutre pour un club absent de la table (nouveau promu…).
const _unknownClub = (primary: Color(0xFF8E8E93), onPrimary: Color(0xFFFFFFFF));

ClubColors clubColorsOf(String shortName) =>
    clubColors[shortName] ?? _unknownClub;

/// La couleur qui représente le club à l'écran : sa principale, sauf si elle
/// est blanche ou noire (Lyon, Toulouse) : elle ne distinguerait rien, on
/// prend alors la seconde.
Color clubAccent(String shortName) {
  final colors = clubColorsOf(shortName);
  final luminance = colors.primary.computeLuminance();
  final isNeutral = luminance > 0.9 || luminance < 0.01;
  return isNeutral ? colors.onPrimary : colors.primary;
}

/// La lueur du mode direct, sur fond noir : l'accent, éclairci s'il est trop
/// sombre pour se voir (Bordeaux, Vannes).
Color clubGlow(String shortName) {
  final accent = clubAccent(shortName);
  if (accent.computeLuminance() >= 0.06) return accent;
  return Color.lerp(accent, const Color(0xFFFFFFFF), 0.4)!;
}
