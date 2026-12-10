import '../../../core/data/espn/espn_team_names.dart';
import '../domain/settings.dart';

/// Le document JSON des réglages, avec des clés lisibles à la main (on peut
/// le corriger en SSH sur le Pi).
Map<String, Object> settingsToJson(Settings settings) => {
  'favoriteTeamId': settings.favoriteTeamId,
  'orientation': settings.orientation.name,
};

/// Les réglages lus dans [json], champ par champ : un champ absent, abîmé
/// ou inconnu reprend sa valeur par défaut sans emporter les autres.
///
/// Ne lève jamais : un fichier corrompu ne doit pas empêcher la box de
/// démarrer.
Settings settingsFromJson(Object? json) {
  if (json is! Map) return const Settings();

  final favorite = json['favoriteTeamId'];
  final orientation = json['orientation'];
  return Settings(
    // Un club retiré de la table n'aurait ni nom ni couleurs : on revient
    // au favori par défaut.
    favoriteTeamId: favorite is String && espnTeamNames.containsKey(favorite)
        ? favorite
        : Settings.defaultFavoriteTeamId,
    orientation:
        ScreenOrientation.values.asNameMap()[orientation] ??
        ScreenOrientation.landscape,
  );
}
