import 'package:freezed_annotation/freezed_annotation.dart';

part 'competition.freezed.dart';

/// Forme d'une compétition : un seul classement, des poules, ou aucun
/// classement (tests internationaux).
enum CompetitionFormat {
  league,
  pools,
  noTable;

  bool get hasTable => this != noTable;
}

/// Une compétition suivie par le boîtier (Top 14, Champions Cup…).
@freezed
class const Competition({
  /// Id ESPN de la ligue (`270559` pour le Top 14).
  required final String id,

  /// Nom complet (« Top 14 »).
  required final String name,

  /// Nom court, pour les bandeaux (« TOP 14 »).
  required final String shortName,

  required final CompetitionFormat format,

  /// Vrai pour une saison d'août à juin (clubs), nommée par son année de
  /// fin ; faux pour une compétition d'une année civile (Coupe du monde).
  final bool crossesNewYear = true,
}) with _$Competition {
  /// La saison ESPN qui contient [day] : `2027` pour la saison 2026-27 d'un
  /// championnat, l'année du jour sinon.
  int seasonOf(DateTime day) =>
      crossesNewYear && day.month >= 8 ? day.year + 1 : day.year;
}
