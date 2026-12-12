import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/competition.dart';
import '../time/clock_sync.dart';
import 'espn/espn_data_source.dart';
import 'rugby_repository.dart';

export 'competitions.dart' show top14;

/// La source ESPN (fichiers locaux ou réseau).
///
/// Volontairement sans valeur par défaut, comme `appConfigProvider` : elle
/// est fournie par `bootstrap()` (ou par un test) via `overrideWithValue`.
final espnDataSourceProvider = Provider<EspnDataSource>(
  (ref) => throw UnimplementedError(
    'espnDataSourceProvider doit être fourni via ProviderScope(overrides: ...)',
  ),
);

/// La source des résumés de match (feuilles de match). Fournie par
/// `bootstrap()` ou par un test, comme [espnDataSourceProvider].
final espnSummarySourceProvider = Provider<EspnSummarySource>(
  (ref) => throw UnimplementedError(
    'espnSummarySourceProvider doit être fourni via ProviderScope(overrides: ...)',
  ),
);

/// Le repository de chaque compétition. Une seule instance par compétition
/// pour toute la vie de l'app : c'est elle qui garde le cache de son
/// classement.
final rugbyRepositoryProvider = Provider.family<RugbyRepository, Competition>((
  ref,
  competition,
) {
  return RugbyRepository(
    dataSource: ref.watch(espnDataSourceProvider),
    competition: competition,
    now: ref.watch(clockProvider),
  );
});
