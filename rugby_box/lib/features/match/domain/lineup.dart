import 'package:freezed_annotation/freezed_annotation.dart';

part 'lineup.freezed.dart';

/// Un joueur de la feuille de match.
@freezed
class const LineupPlayer({
  /// Numéro de maillot : 1 à 15 pour les titulaires, 16 et plus sur le
  /// banc. Le numéro dit aussi le poste (voir [positionName]).
  required final int number,

  /// Nom complet (`'Marius Domon'`).
  required final String name,

  /// Nom de famille, pour les places étroites (`'Domon'`,
  /// `'Jean-Christophe'`).
  required final String lastName,
}) with _$LineupPlayer;

/// La feuille de match d'une équipe, chaque liste triée par numéro.
@freezed
class const TeamLineup({
  required final List<LineupPlayer> starters,
  required final List<LineupPlayer> replacements,
}) with _$TeamLineup;

extension TeamLineupLookup on TeamLineup {
  /// Le joueur au numéro [number], ou `null` s'il n'est pas sur la feuille.
  LineupPlayer? player(int number) => [
    ...starters,
    ...replacements,
  ].where((p) => p.number == number).firstOrNull;
}

/// Les deux feuilles d'un match.
@freezed
class const MatchLineup({
  required final TeamLineup home,
  required final TeamLineup away,
}) with _$MatchLineup;

/// Le dernier numéro des titulaires.
const lastStarterNumber = 15;

/// Le poste qui va avec le numéro [number], en français. Au rugby à XV, le
/// numéro fixe le poste du titulaire : ESPN ne donne les postes qu'en
/// anglais, et rien pour le banc.
String positionName(int number) => switch (number) {
  1 => 'Pilier gauche',
  2 => 'Talonneur',
  3 => 'Pilier droit',
  4 || 5 => '2e ligne',
  6 || 7 => '3e ligne aile',
  8 => '3e ligne centre',
  9 => 'Demi de mêlée',
  10 => 'Demi d’ouverture',
  11 || 14 => 'Ailier',
  12 || 13 => 'Centre',
  15 => 'Arrière',
  _ => 'Remplaçant',
};
