import 'package:flutter_riverpod/flutter_riverpod.dart';

extension CurrentValue<T> on AsyncValue<T> {
  /// Cet état, sans la valeur d'avant quand elle ne vaut plus rien.
  ///
  /// Quand un provider se recalcule parce qu'une de ses dépendances a
  /// changé (`isReloading`), Riverpod garde l'ancienne valeur, calculée sur
  /// les anciennes entrées : à la fin de la visite guidée, les matchs de la
  /// démo restaient quelques secondes à l'écran (vu le 14/12). Riverpod ne
  /// sait pas l'oublier côté provider : on l'ignore à la lecture.
  ///
  /// Un réessai après une panne est aussi un `AsyncLoading` qui garde la
  /// valeur, mais il porte l'erreur : là, la dernière valeur connue reste
  /// la bonne à montrer.
  AsyncValue<T> get current =>
      isReloading && !hasError ? AsyncLoading<T>() : this;
}
