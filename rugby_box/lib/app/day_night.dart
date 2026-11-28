import 'dart:ui' show Brightness;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Jour (fond clair) ou nuit (fond noir).
///
/// Pour l'instant toujours la nuit, et basculé à la main par le simulateur
/// en développement. À venir : le choix automatique selon l'heure de Paris.
final brightnessProvider = NotifierProvider<BrightnessNotifier, Brightness>(
  BrightnessNotifier.new,
);

class BrightnessNotifier extends Notifier<Brightness> {
  @override
  Brightness build() => Brightness.dark;

  void toggle() =>
      state = state == Brightness.dark ? Brightness.light : Brightness.dark;
}
