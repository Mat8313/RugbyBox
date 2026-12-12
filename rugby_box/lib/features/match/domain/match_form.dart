import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/domain/team.dart';

part 'match_form.freezed.dart';

enum GameResult { win, draw, loss }

/// Un match passé, vu par une équipe.
@freezed
class const PastGame({
  required final DateTime kickoffUtc,
  required final Team opponent,

  /// Vrai si l'équipe recevait.
  required final bool atHome,

  /// Les points de l'équipe, puis ceux de l'adversaire.
  required final int score,
  required final int opponentScore,

  /// Le nom court de la compétition (`'TOP 14'`), `null` si elle n'est pas
  /// au catalogue.
  required final String? competition,
}) with _$PastGame;

extension PastGameResult on PastGame {
  GameResult get result => score > opponentScore
      ? GameResult.win
      : score < opponentScore
      ? GameResult.loss
      : GameResult.draw;
}

/// Avant un match : la forme de chaque équipe (ses derniers matchs, du plus
/// récent au plus ancien) et leurs dernières rencontres, vues par l'équipe
/// qui reçoit.
@freezed
class const MatchForm({
  required final List<PastGame> home,
  required final List<PastGame> away,
  required final List<PastGame> headToHead,
}) with _$MatchForm;

extension MatchFormEmpty on MatchForm {
  bool get isEmpty => home.isEmpty && away.isEmpty && headToHead.isEmpty;
}
