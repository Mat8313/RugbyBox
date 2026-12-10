import '../../../core/data/competitions.dart';

/// Sens dans lequel la box est posée.
enum ScreenOrientation { landscape, portrait }

/// Les choix de la personne qui a reçu la box, gardés sur la carte SD.
///
/// Immuable : on en fabrique un nouveau avec [copyWith].
class Settings {
  const Settings({
    this.favoriteTeamId = defaultFavoriteTeamId,
    this.orientation = ScreenOrientation.landscape,
    this.followedCompetitionIds = defaultFollowedCompetitionIds,
  });

  /// RC Toulon : l'équipe de départ, avant tout réglage.
  static const defaultFavoriteTeamId = '25986';

  /// Id ESPN de l'équipe favorite.
  final String favoriteTeamId;

  final ScreenOrientation orientation;

  /// Ids ESPN des compétitions affichées. Jamais vide.
  final Set<String> followedCompetitionIds;

  Settings copyWith({
    String? favoriteTeamId,
    ScreenOrientation? orientation,
    Set<String>? followedCompetitionIds,
  }) => Settings(
    favoriteTeamId: favoriteTeamId ?? this.favoriteTeamId,
    orientation: orientation ?? this.orientation,
    followedCompetitionIds:
        followedCompetitionIds ?? this.followedCompetitionIds,
  );

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.favoriteTeamId == favoriteTeamId &&
      other.orientation == orientation &&
      other.followedCompetitionIds.length == followedCompetitionIds.length &&
      other.followedCompetitionIds.containsAll(followedCompetitionIds);

  @override
  int get hashCode => Object.hash(
    favoriteTeamId,
    orientation,
    Object.hashAllUnordered(followedCompetitionIds),
  );

  @override
  String toString() =>
      'Settings(favoriteTeamId: $favoriteTeamId, orientation: $orientation, '
      'followedCompetitionIds: $followedCompetitionIds)';
}
