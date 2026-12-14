import 'package:flutter/widgets.dart';

/// Envoyée par une page qu'on vient de toucher (un onglet de poule) : le
/// carrousel de l'accueil y reste un moment de plus, au lieu de partir
/// juste sous le doigt.
class CarouselHold extends Notification {
  const CarouselHold();
}
