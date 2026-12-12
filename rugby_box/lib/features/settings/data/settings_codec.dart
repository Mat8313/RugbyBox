import '../../../core/data/competitions.dart';
import '../../../core/data/espn/espn_team_names.dart';
import '../domain/carousel_settings.dart';
import '../domain/settings.dart';

/// Le document JSON des réglages, avec des clés lisibles à la main (on peut
/// le corriger en SSH sur le Pi).
Map<String, Object> settingsToJson(Settings settings) => {
  'favoriteTeamId': settings.favoriteTeamId,
  'orientation': settings.orientation.name,
  'followedCompetitionIds': settings.followedCompetitionIds.toList(),
  'setupDone': settings.setupDone,
  'liveLock': settings.liveLock.name,
  'carousel': {
    'intervalSeconds': settings.carousel.intervalSeconds,
    'order': settings.carousel.order,
    'hidden': settings.carousel.hidden.toList(),
    'home': settings.carousel.home,
  },
};

/// Les réglages lus dans [json], champ par champ : un champ absent, abîmé
/// ou inconnu reprend sa valeur par défaut sans emporter les autres.
///
/// Ne lève jamais : un fichier corrompu ne doit pas empêcher la box de
/// démarrer.
///
/// Sans document lisible (premier démarrage, ou fichier perdu), le parcours
/// du premier démarrage est à faire. Un document écrit avant ce parcours
/// n'a pas `setupDone` : sa box est déjà réglée.
Settings settingsFromJson(Object? json) {
  if (json is! Map) return const Settings(setupDone: false);

  final favorite = json['favoriteTeamId'];
  final orientation = json['orientation'];
  final competitions = json['followedCompetitionIds'];
  final setupDone = json['setupDone'];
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
    // Seul un `false` explicite relance le parcours.
    setupDone: setupDone != false,
    liveLock:
        LiveLock.values.asNameMap()[json['liveLock']] ?? LiveLock.favoriteFirst,
    carousel: _carouselFromJson(json['carousel']),
  );
}

/// Le carrousel lu dans [json], champ par champ comme le reste.
CarouselSettings _carouselFromJson(Object? json) {
  if (json is! Map) return const CarouselSettings();

  const defaults = CarouselSettings();
  final seconds = json['intervalSeconds'];
  final home = json['home'];
  List<String> strings(Object? list) => [
    if (list is List)
      for (final id in list)
        if (id is String) id,
  ];
  return CarouselSettings(
    intervalSeconds: carouselIntervalChoices.contains(seconds)
        ? seconds as int
        : defaults.intervalSeconds,
    order: strings(json['order']),
    hidden: strings(json['hidden']).toSet(),
    home: home is String ? home : defaults.home,
  );
}
