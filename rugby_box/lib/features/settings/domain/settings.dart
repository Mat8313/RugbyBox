/// Sens dans lequel la box est posée.
enum ScreenOrientation { landscape, portrait }

/// Les choix de la personne qui a reçu la box, gardés sur la carte SD.
///
/// Immuable : on en fabrique un nouveau avec [copyWith].
class Settings {
  const Settings({
    this.favoriteTeamId = defaultFavoriteTeamId,
    this.orientation = ScreenOrientation.landscape,
  });

  /// RC Toulon : l'équipe de départ, avant tout réglage.
  static const defaultFavoriteTeamId = '25986';

  /// Id ESPN de l'équipe favorite.
  final String favoriteTeamId;

  final ScreenOrientation orientation;

  Settings copyWith({String? favoriteTeamId, ScreenOrientation? orientation}) =>
      Settings(
        favoriteTeamId: favoriteTeamId ?? this.favoriteTeamId,
        orientation: orientation ?? this.orientation,
      );

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.favoriteTeamId == favoriteTeamId &&
      other.orientation == orientation;

  @override
  int get hashCode => Object.hash(favoriteTeamId, orientation);

  @override
  String toString() =>
      'Settings(favoriteTeamId: $favoriteTeamId, orientation: $orientation)';
}
