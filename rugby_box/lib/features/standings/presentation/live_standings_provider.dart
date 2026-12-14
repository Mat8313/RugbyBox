import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/current_value.dart';
import '../../../core/domain/competition.dart';
import '../../../core/domain/match.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../../match/domain/match_event.dart';
import '../../match/presentation/match_providers.dart';
import '../domain/live_standings.dart';
import 'standings_notifier.dart';

/// Le classement provisoire de [competition] pendant ses matchs en cours,
/// ou `null` quand il n'y en a pas : aucun match en cours, barème pas
/// vérifié ([bonusRuleOf]) ou classement pas encore là.
///
/// Les scores viennent des matchs du jour ; les essais, du fil de chaque
/// match en cours (un résumé ESPN toutes les 30 s par match). Tant que le
/// fil n'est pas arrivé, le calcul se fait sans bonus offensif.
final liveStandingsProvider = Provider.autoDispose
    .family<List<LiveStanding>?, Competition>((ref, competition) {
      final rule = bonusRuleOf(competition.id);
      if (rule == null) return null;

      final playing = [
        for (final match
            in ref.watch(matchesProvider).current.value ?? const <Match>[])
          if (match.competition.id == competition.id &&
              match.status == MatchStatus.inProgress)
            match,
      ];
      if (playing.isEmpty) return null;

      final table = ref.watch(standingsProvider(competition)).current.value;
      if (table == null || table.isEmpty) return null;

      return applyLiveScores(table, [
        for (final match in playing) _liveScore(ref, match),
      ], rule);
    });

LiveScore _liveScore(Ref ref, Match match) {
  final tries = ref
      .watch(
        matchTimelineProvider((
          competitionId: match.competition.id,
          matchId: match.id,
        )),
      )
      .value
      ?.tries;
  return LiveScore(
    homeId: match.homeTeam.id,
    awayId: match.awayTeam.id,
    homeScore: match.homeScore ?? 0,
    awayScore: match.awayScore ?? 0,
    homeTries: tries?.home,
    awayTries: tries?.away,
  );
}
