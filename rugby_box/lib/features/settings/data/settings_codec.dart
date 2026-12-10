import '../../../core/data/competitions.dart';
import '../../../core/data/espn/espn_team_names.dart';
import '../domain/settings.dart';

/// Le document JSON des réglages, avec des clés lisibles à la main (on peut
/// le corriger en SSH sur le Pi).
Map<String, Object> settingsToJson(Settings settings) => {
  'favoriteTeamId': settings.favoriteTeamId,
  'orientation': settings.orientation.name,
  'followedCompetitionIds': settings.followedCompetitionIds.toList(),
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
  final competitions = json['followedCompetitionIds'];
  final followed = {
    if (competitions is List)
      for (final id in competitions)
        if (id is String && competitionById(id) != null) id,
  };
  return Settings(
    // Un club retiré de la table n'aurait ni nom ni couleurs : on revient
    // au favori par défaut.
    favoriteTeamId: favorite is String && espnTeamNames.containsKey(favorite)
        ? favorite
        : Settings.defaultFavoriteTeamId,
    orientation:
        ScreenOrientation.values.asNameMap()[orientation] ??
        ScreenOrientation.landscape,
    // Rien de lisible : on suit les compétitions par défaut plutôt qu'aucune.
    followedCompetitionIds: followed.isEmpty
        ? defaultFollowedCompetitionIds
        : followed,
  );
}
