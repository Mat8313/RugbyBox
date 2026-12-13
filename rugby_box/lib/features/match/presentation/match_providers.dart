import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/data_providers.dart';
import '../../../core/data/espn/espn_data_source.dart';
import '../../../core/data/espn/espn_dtos.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../data/form_mapper.dart';
import '../data/lineup_mapper.dart';
import '../data/timeline_mapper.dart';
import '../domain/lineup.dart';
import '../domain/match_event.dart';
import '../domain/match_form.dart';

/// Désigne un match pour ESPN : sa compétition (la ligue) et son id.
///
/// Pas le `Match` lui-même : son score change en direct, et chaque nouveau
/// score redemanderait le résumé.
typedef MatchRef = ({String competitionId, String matchId});

/// Dans combien de temps redemander le résumé, d'après l'état qu'ESPN y
/// donne : vite en direct (le fil avance), de temps en temps avant le
/// match (la compo peut paraître), jamais après (`null`).
Duration? summaryRefreshDelay(EspnSummaryDto summary) =>
    switch (summary.header?.competitions?.firstOrNull?.status?.type?.state) {
      'in' => liveRefresh,
      'pre' => soonRefresh,
      _ => null,
    };

/// Le résumé ESPN du match : un seul appel nourrit la compo, le fil et la
/// forme.
///
/// Demandé à l'ouverture de la page du match, oublié à sa fermeture
/// (`autoDispose`), redemandé selon [summaryRefreshDelay] tant que la page
/// est ouverte. Une panne prévue est réessayée toutes les minutes
/// ([retryMatches]).
final matchSummaryProvider = FutureProvider.autoDispose
    .family<EspnSummaryDto, MatchRef>((ref, match) async {
      final EspnSummarySource source =
          ref.watch(demoSourcesProvider)?.summary ??
          ref.watch(espnSummarySourceProvider);
      final summary = await source.fetchSummary(
        match.competitionId,
        match.matchId,
      );
      // Jeté ou relancé pendant l'attente : `onDispose` ne viendrait plus, le
      // minuteur appellerait un provider mort.
      if (!ref.mounted) return summary;
      if (summaryRefreshDelay(summary) case final delay?) {
        final timer = Timer(delay, ref.invalidateSelf);
        ref.onDispose(timer.cancel);
      }
      return summary;
    }, retry: retryMatches);

/// Les feuilles du match, ou `null` si ESPN ne les a pas encore publiées.
final matchLineupProvider = Provider.autoDispose
    .family<AsyncValue<MatchLineup?>, MatchRef>(
      (ref, match) =>
          _fromSummary(ref.watch(matchSummaryProvider(match)), mapEspnLineup),
    );

/// Le fil du match : points et cartons, dans l'ordre du match.
final matchTimelineProvider = Provider.autoDispose
    .family<AsyncValue<List<MatchEvent>>, MatchRef>(
      (ref, match) =>
          _fromSummary(ref.watch(matchSummaryProvider(match)), mapEspnTimeline),
    );

/// La forme des deux équipes et leurs face-à-face.
final matchFormProvider = Provider.autoDispose
    .family<AsyncValue<MatchForm>, MatchRef>(
      (ref, match) =>
          _fromSummary(ref.watch(matchSummaryProvider(match)), mapEspnForm),
    );

/// Traduit le résumé avec [map], sans perdre l'erreur.
///
/// Pas `whenData` : pendant un réessai, Riverpod rend un `AsyncLoading` qui
/// porte l'erreur, et `whenData` la perdrait (une roue sans fin à
/// l'écran). Une valeur déjà reçue passe avant l'erreur d'un
/// rafraîchissement raté : on garde la compo à l'écran.
AsyncValue<T> _fromSummary<T>(
  AsyncValue<EspnSummaryDto> summary,
  T Function(EspnSummaryDto) map,
) => switch (summary) {
  AsyncValue(hasValue: true, :final requireValue) => AsyncData(
    map(requireValue),
  ),
  AsyncValue(:final error?, :final stackTrace) => AsyncError(
    error,
    stackTrace ?? StackTrace.empty,
  ),
  _ => const AsyncLoading(),
};
