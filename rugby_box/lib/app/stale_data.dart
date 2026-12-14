import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/time/freshness.dart';
import '../features/fixtures/presentation/matches_notifier.dart';

/// Heure UTC du dernier chargement réussi des matchs, seulement quand
/// l'écran montre des données périmées : le dernier chargement a échoué
/// mais une ancienne valeur reste affichée. `null` le reste du temps.
///
/// Sans panne, les données peuvent avoir 30 min (rythme sans match) en toute
/// normalité : inutile d'inquiéter. Sans aucune valeur, la page affiche déjà
/// son propre message d'erreur.
final staleSinceProvider = Provider<DateTime?>((ref) {
  final matches = ref.watch(matchesProvider);
  if (!matches.hasError || !matches.hasValue) return null;
  return latestOf([
    for (final repository in followedRepositories(ref))
      repository.lastSuccessUtc,
  ]);
});
