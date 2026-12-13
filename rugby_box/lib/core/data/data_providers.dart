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

/// Les données de la visite guidée : tant qu'elle dure, elles remplacent
/// ESPN partout (matchs, classements, feuilles de match). `null` hors
/// visite. Branchées par `bootstrap()` ; vides par défaut (tests).
typedef DemoSources = ({EspnDataSource data, EspnSummarySource summary});

final demoSourcesProvider = Provider<DemoSources?>((ref) => null);

/// Le repository de chaque compétition. Une seule instance par compétition
/// tant que la source ne change pas (début ou fin de la visite guidée) :
/// c'est elle qui garde le cache de son classement.
final rugbyRepositoryProvider = Provider.family<RugbyRepository, Competition>((
  ref,
  competition,
) {
  return RugbyRepository(
    dataSource:
        ref.watch(demoSourcesProvider)?.data ??
        ref.watch(espnDataSourceProvider),
    competition: competition,
    now: ref.watch(clockProvider),
  );
});
