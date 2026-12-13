import 'package:freezed_annotation/freezed_annotation.dart';

part 'carousel_settings.freezed.dart';

/// Les ids des pages du carrousel, gardés sur la carte : ne jamais les
/// renommer.
abstract final class CarouselPageIds {
  static const favorite = 'favorite';
  static const multiplex = 'multiplex';

  /// Les matchs en direct qui n'ont pas d'autre page.
  static const live = 'live';
  static const matches = 'matches';

  /// La page de classement d'une compétition.
  static String standings(String competitionId) => 'standings:$competitionId';
}

/// Les durées par page proposées, en secondes ; 0 arrête la rotation.
const carouselIntervalChoices = [8, 12, 20, 30, 60, 0];

/// Les réglages du carrousel.
@freezed
class const CarouselSettings({
  /// Temps passé sur chaque page, parmi [carouselIntervalChoices] ; 0 pour
  /// ne pas tourner.
  final int intervalSeconds = 12,

  /// L'ordre choisi des pages ([CarouselPageIds]) ; vide pour l'ordre de
  /// départ.
  final List<String> order = const [],

  /// Les pages masquées.
  final Set<String> hidden = const {},

  /// La page du démarrage (et du retour, rotation arrêtée).
  final String home = CarouselPageIds.favorite,
}) with _$CarouselSettings {
  /// `null` quand la rotation est arrêtée.
  Duration? get interval =>
      intervalSeconds == 0 ? null : Duration(seconds: intervalSeconds);

  /// [id] déplacée de [delta] places (-1 : monter) parmi [all], toutes les
  /// pages possibles. Rien ne change au bord de la liste.
  CarouselSettings moved(List<String> all, String id, int delta) {
    final pages = arrangeCarousel(all, copyWith(hidden: const {}));
    final from = pages.indexOf(id);
    final to = from + delta;
    if (from < 0 || to < 0 || to >= pages.length) return this;
    pages
      ..removeAt(from)
      ..insert(to, id);
    return copyWith(order: pages);
  }

  /// Faux pour la dernière page encore affichée parmi [all].
  bool canHide(List<String> all, String id) =>
      all.any((other) => other != id && !hidden.contains(other));

  /// [id] affichée ou masquée ; la dernière page affichée le reste.
  CarouselSettings withVisible(
    List<String> all,
    String id, {
    required bool visible,
  }) {
    if (visible) return copyWith(hidden: {...hidden}..remove(id));
    if (!canHide(all, id)) return this;
    return copyWith(hidden: {...hidden, id});
  }
}

/// Les pages à afficher, dans l'ordre : celles d'[available] (qui existent
/// en ce moment, dans l'ordre de départ) sauf les masquées, rangées selon
/// l'ordre choisi. Une page que l'ordre choisi ne connaît pas (une
/// compétition suivie depuis) vient à la fin.
///
/// Jamais vide tant qu'[available] ne l'est pas : tout masqué, la première
/// page reste.
List<String> arrangeCarousel(
  List<String> available,
  CarouselSettings settings,
) {
  int place(String id) {
    final chosen = settings.order.indexOf(id);
    return chosen >= 0 ? chosen : settings.order.length + available.indexOf(id);
  }

  final shown = [
    for (final id in available)
      if (!settings.hidden.contains(id)) id,
  ]..sort((a, b) => place(a).compareTo(place(b)));
  return shown.isEmpty ? available.take(1).toList() : shown;
}

/// La place de la page d'accueil dans [pages], 0 si elle n'y est pas.
int carouselHomeIndex(List<String> pages, CarouselSettings settings) {
  final index = pages.indexOf(settings.home);
  return index < 0 ? 0 : index;
}
