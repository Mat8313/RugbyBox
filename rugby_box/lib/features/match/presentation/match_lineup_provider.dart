import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/data_providers.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../data/lineup_mapper.dart';
import '../domain/lineup.dart';

/// Désigne un match pour ESPN : sa compétition (la ligue) et son id.
///
/// Pas le `Match` lui-même : son score change en direct, et chaque nouveau
/// score redemanderait la feuille.
typedef MatchRef = ({String competitionId, String matchId});

/// Les feuilles du match, ou `null` si ESPN ne les a pas encore publiées.
///
/// Demandées à l'ouverture de la page du match, oubliées à sa fermeture
/// (`autoDispose`) : la prochaine ouverture repart de la version d'ESPN.
/// Une panne prévue est réessayée toutes les minutes ([retryMatches]).
final matchLineupProvider = FutureProvider.autoDispose
    .family<MatchLineup?, MatchRef>((ref, match) async {
      final summary = await ref
          .watch(espnSummarySourceProvider)
          .fetchSummary(match.competitionId, match.matchId);
      return mapEspnLineup(summary);
    }, retry: retryMatches);
