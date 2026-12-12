import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/domain/standing_row.dart';

part 'live_standings.freezed.dart';

/// Le barème des bonus d'une compétition. Victoire 4, nul 2, défaite 0 ;
/// bonus offensif : gagner avec au moins 3 essais de plus que l'adversaire.
@freezed
class const BonusRule({
  /// Bonus défensif : perdre de ce nombre de points ou moins.
  required final int losingMargin,
}) with _$BonusRule;

/// Le barème de la compétition [competitionId], ou `null` s'il n'a pas été
/// vérifié : pas de classement en direct plutôt qu'un classement faux.
///
/// Vérifié le 12/12/2026 sur les classements ESPN 2026-27 : le Top 14
/// (défaite de 5 points ou moins) et la Champions Cup (7 points ou moins ;
/// l'EPCR a repris le bonus offensif du Top 14).
BonusRule? bonusRuleOf(String competitionId) => switch (competitionId) {
  '270559' => const BonusRule(losingMargin: 5),
  '271937' => const BonusRule(losingMargin: 7),
  _ => null,
};

/// Le score d'un match en cours. Les essais sont `null` s'ils sont
/// inconnus (fil du match pas encore reçu) : pas de bonus offensif alors.
@freezed
class const LiveScore({
  required final String homeId,
  required final String awayId,
  required final int homeScore,
  required final int awayScore,
  final int? homeTries,
  final int? awayTries,
}) with _$LiveScore;

/// Une ligne du classement provisoire.
@freezed
class const LiveStanding({
  /// La ligne recalculée, avec son nouveau rang.
  required final StandingRow row,

  /// Le rang au classement officiel.
  required final int previousRank,

  /// Vrai si l'équipe joue en ce moment.
  required final bool playing,
}) with _$LiveStanding {
  /// Places gagnées (positif) ou perdues (négatif).
  int get rankChange => previousRank - row.rank;
}

/// Le classement [table] si les matchs [scores] s'arrêtaient maintenant.
///
/// Chaque poule est reclassée à part : points, puis différence, puis ordre
/// officiel. C'est une approximation : les vrais départages (confrontations
/// directes…) ne sont pas recalculés.
List<LiveStanding> applyLiveScores(
  List<StandingRow> table,
  List<LiveScore> scores,
  BonusRule rule,
) {
  final updated = [for (final row in table) _applyAll(row, scores, rule)];

  final groups = <String?>[];
  for (final row in table) {
    if (!groups.contains(row.group)) groups.add(row.group);
  }

  return [
    for (final group in groups)
      ..._rank(updated.where((s) => s.row.group == group)),
  ];
}

LiveStanding _applyAll(
  StandingRow row,
  List<LiveScore> scores,
  BonusRule rule,
) {
  var current = row;
  var playing = false;
  for (final score in scores) {
    final isHome = score.homeId == row.team.id;
    if (!isHome && score.awayId != row.team.id) continue;
    playing = true;
    current = _apply(
      current,
      rule,
      scored: isHome ? score.homeScore : score.awayScore,
      conceded: isHome ? score.awayScore : score.homeScore,
      tries: isHome ? score.homeTries : score.awayTries,
      triesAgainst: isHome ? score.awayTries : score.homeTries,
    );
  }
  return LiveStanding(row: current, previousRank: row.rank, playing: playing);
}

StandingRow _apply(
  StandingRow row,
  BonusRule rule, {
  required int scored,
  required int conceded,
  required int? tries,
  required int? triesAgainst,
}) {
  final won = scored > conceded;
  final lost = scored < conceded;
  final tryBonus =
      won && tries != null && triesAgainst != null && tries - triesAgainst >= 3
      ? 1
      : 0;
  final losingBonus = lost && conceded - scored <= rule.losingMargin ? 1 : 0;
  return row.copyWith(
    won: row.won + (won ? 1 : 0),
    drawn: row.drawn + (!won && !lost ? 1 : 0),
    lost: row.lost + (lost ? 1 : 0),
    pointsFor: row.pointsFor + scored,
    pointsAgainst: row.pointsAgainst + conceded,
    tryBonus: row.tryBonus + tryBonus,
    losingBonus: row.losingBonus + losingBonus,
    points: row.points + (won ? 4 : (lost ? 0 : 2)) + tryBonus + losingBonus,
  );
}

/// Trie une poule et numérote ses rangs à partir de 1.
List<LiveStanding> _rank(Iterable<LiveStanding> group) {
  final sorted = group.toList()
    ..sort(
      (a, b) => switch (b.row.points.compareTo(a.row.points)) {
        0 => switch (b.row.pointsDifference.compareTo(a.row.pointsDifference)) {
          0 => a.previousRank.compareTo(b.previousRank),
          final byDifference => byDifference,
        },
        final byPoints => byPoints,
      },
    );
  return [
    for (final (i, standing) in sorted.indexed)
      standing.copyWith(row: standing.row.copyWith(rank: i + 1)),
  ];
}
