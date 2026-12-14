import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/current_value.dart';
import '../../../core/domain/match.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../../fixtures/presentation/upcoming_matches_notifier.dart';
import '../../match/domain/match_form.dart';
import '../../match/presentation/match_providers.dart';
import '../domain/team_matches.dart';

/// Les matchs du jour et ceux des jours suivants, ensemble : une valeur
/// quand les deux sont là, sinon la première erreur, sinon le chargement.
/// Pas `whenData` : pendant un réessai, l'erreur se perdrait.
AsyncValue<(List<Match>, List<Match>)> _todayAndUpcoming(Ref ref) {
  final today = ref.watch(matchesProvider).current;
  final upcoming = ref.watch(upcomingMatchesProvider).current;
  if (today.hasValue && upcoming.hasValue) {
    return AsyncData((today.requireValue, upcoming.requireValue));
  }
  for (final value in [today, upcoming]) {
    if (value case AsyncValue(:final error?, :final stackTrace)) {
      return AsyncError(error, stackTrace ?? StackTrace.empty);
    }
  }
  return const AsyncLoading();
}

/// Les prochains matchs d'une équipe, par son id ESPN (voir
/// [teamNextMatches]).
final teamNextMatchesProvider = Provider.autoDispose
    .family<AsyncValue<List<Match>>, String>(
      (ref, teamId) => switch (_todayAndUpcoming(ref)) {
        AsyncData(value: (final today, final upcoming)) => AsyncData(
          teamNextMatches(today, upcoming, teamId),
        ),
        AsyncError(:final error, :final stackTrace) => AsyncError(
          error,
          stackTrace,
        ),
        _ => const AsyncLoading(),
      },
    );

/// Les derniers matchs d'une équipe, du plus récent au plus ancien, lus
/// dans le résumé ESPN de son match du jour ou de son prochain match.
/// `null` sans match en vue : ESPN ne donne pas la forme autrement.
final teamFormProvider = Provider.autoDispose
    .family<AsyncValue<List<PastGame>?>, String>((ref, teamId) {
      final AsyncValue<(List<Match>, List<Match>)> matches = _todayAndUpcoming(
        ref,
      );
      switch (matches) {
        case AsyncError(:final error, :final stackTrace):
          return AsyncError(error, stackTrace);
        case AsyncData(value: (final today, final upcoming)):
          final match = teamFormMatch(today, upcoming, teamId);
          if (match == null) return const AsyncData(null);
          final form = ref.watch(
            matchFormProvider((
              competitionId: match.competition.id,
              matchId: match.id,
            )),
          );
          final atHome = match.homeTeam.id == teamId;
          return switch (form) {
            AsyncValue(hasValue: true, :final requireValue) => AsyncData(
              atHome ? requireValue.home : requireValue.away,
            ),
            AsyncValue(:final error?, :final stackTrace) => AsyncError(
              error,
              stackTrace ?? StackTrace.empty,
            ),
            _ => const AsyncLoading(),
          };
        default:
          return const AsyncLoading();
      }
    });
