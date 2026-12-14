import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/competitions.dart';
import '../../../core/data/current_value.dart';
import '../../../core/domain/match.dart';
import '../../../core/domain/standing_row.dart';
import '../../../core/ui/club_colors.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../../fixtures/presentation/upcoming_matches_notifier.dart';
import '../../settings/presentation/settings_notifier.dart';
import '../../standings/presentation/standings_notifier.dart';
import '../domain/favorite_match.dart';

/// Id ESPN de l'équipe favorite, tiré des réglages.
///
/// `select` : les pages ne se redessinent pas quand seule l'orientation
/// change.
final favoriteTeamIdProvider = Provider<String>(
  (ref) => ref.watch(settingsProvider.select((s) => s.favoriteTeamId)),
);

/// Le match du favori aujourd'hui (`null` s'il ne joue pas), avec l'état de
/// chargement des matchs.
///
/// Un provider dérivé : il ne va rien chercher lui-même, il combine les
/// matchs et le favori, et se recalcule dès que l'un des deux change.
final favoriteMatchProvider = Provider<AsyncValue<Match?>>((ref) {
  final teamId = ref.watch(favoriteTeamIdProvider);
  return ref
      .watch(matchesProvider)
      .current
      .whenData((matches) => findFavoriteMatch(matches, teamId));
});

/// Le prochain match du favori dans les jours qui viennent (`null` s'il
/// n'en a pas, ou tant qu'on ne le sait pas) : la page du favori l'annonce
/// les jours où il ne joue pas.
final nextFavoriteMatchProvider = Provider<Match?>((ref) {
  final teamId = ref.watch(favoriteTeamIdProvider);
  final upcoming = ref.watch(upcomingMatchesProvider).current.value;
  return upcoming == null ? null : findFavoriteMatch(upcoming, teamId);
});

/// La ligne du favori au classement du Top 14 (`null` s'il n'y figure
/// pas) : les favoris possibles sont les clubs du Top 14.
final favoriteStandingProvider = Provider<AsyncValue<StandingRow?>>((ref) {
  final teamId = ref.watch(favoriteTeamIdProvider);
  return ref
      .watch(standingsProvider(top14))
      .current
      .whenData(
        (rows) => rows.where((row) => row.team.id == teamId).firstOrNull,
      );
});

/// La couleur du favori (pour teinter les pages), `null` tant que le
/// classement n'est pas chargé.
final favoriteAccentProvider = Provider<Color?>((ref) {
  final team = ref.watch(favoriteStandingProvider).value?.team;
  return team == null ? null : clubAccent(team.shortName);
});
