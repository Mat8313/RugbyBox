import '../../../core/data/competitions.dart';

/// Sens dans lequel la box est posée.
enum ScreenOrientation { landscape, portrait }

/// La page que le carrousel garde à l'écran pendant un match en direct.
enum LiveLock {
  /// Celle du favori s'il joue, sinon le Multiplex, sinon la Journée.
  favoriteFirst,

  /// Le Multiplex, sinon la Journée, même si le favori joue.
  matches,

  /// Aucune : le carrousel tourne comme d'habitude.
  off,
}

/// Les choix de la personne qui a reçu la box, gardés sur la carte SD.
///
/// Immuable : on en fabrique un nouveau avec [copyWith].
class Settings {
  const Settings({
    this.favoriteTeamId = defaultFavoriteTeamId,
    this.orientation = ScreenOrientation.landscape,
    this.followedCompetitionIds = defaultFollowedCompetitionIds,
    this.setupDone = true,
    this.liveLock = LiveLock.favoriteFirst,
  });

  /// RC Toulon : l'équipe de départ, avant tout réglage.
  static const defaultFavoriteTeamId = '25986';

  /// Id ESPN de l'équipe favorite.
  final String favoriteTeamId;

  final ScreenOrientation orientation;

  /// Ids ESPN des compétitions affichées. Jamais vide.
  final Set<String> followedCompetitionIds;

  /// Faux tant que le parcours du premier démarrage n'est pas terminé.
  ///
  /// Vrai par défaut : seule une carte sans réglages (premier démarrage,
  /// voir `settingsFromJson`) le demande. Les tests et le simulateur
  /// arrivent ainsi directement sur le carrousel.
  final bool setupDone;

  /// Ce que le carrousel garde à l'écran pendant un match en direct.
  final LiveLock liveLock;

  Settings copyWith({
    String? favoriteTeamId,
    ScreenOrientation? orientation,
    Set<String>? followedCompetitionIds,
    bool? setupDone,
    LiveLock? liveLock,
  }) => Settings(
    favoriteTeamId: favoriteTeamId ?? this.favoriteTeamId,
    orientation: orientation ?? this.orientation,
    followedCompetitionIds:
        followedCompetitionIds ?? this.followedCompetitionIds,
    setupDone: setupDone ?? this.setupDone,
    liveLock: liveLock ?? this.liveLock,
  );

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.favoriteTeamId == favoriteTeamId &&
      other.orientation == orientation &&
      other.followedCompetitionIds.length == followedCompetitionIds.length &&
      other.followedCompetitionIds.containsAll(followedCompetitionIds) &&
      other.setupDone == setupDone &&
      other.liveLock == liveLock;

  @override
  int get hashCode => Object.hash(
    favoriteTeamId,
    orientation,
    Object.hashAllUnordered(followedCompetitionIds),
    setupDone,
    liveLock,
  );

  @override
  String toString() =>
      'Settings(favoriteTeamId: $favoriteTeamId, orientation: $orientation, '
      'followedCompetitionIds: $followedCompetitionIds, '
      'setupDone: $setupDone, liveLock: $liveLock)';
}
