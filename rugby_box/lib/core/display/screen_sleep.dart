import '../time/paris_time.dart';

/// La plage d'extinction de l'écran, en heures de Paris depuis minuit.
/// Une plage peut passer minuit (`start` après `end`).
class SleepWindow {
  const SleepWindow({
    this.start = const Duration(hours: 1),
    this.end = const Duration(hours: 7),
  });

  final Duration start;
  final Duration end;

  /// Vrai si [timeOfDay] (depuis minuit) est dans la plage ; le début est
  /// compris, la fin non.
  bool contains(Duration timeOfDay) => start <= end
      ? timeOfDay >= start && timeOfDay < end
      : timeOfDay >= start || timeOfDay < end;
}

/// Combien de temps un appui rallume l'écran pendant la nuit.
const wakeDuration = Duration(minutes: 2);

/// Vrai si l'écran doit être allumé à [nowUtc].
///
/// Éteint pendant [window], sauf pendant un match en direct, dans les
/// [wakeDuration] qui suivent un appui, ou tant que l'horloge n'est pas
/// réglée (on ne sait pas l'heure : dans le doute, allumé).
bool isScreenOn({
  required DateTime nowUtc,
  required bool clockSynced,
  required bool liveMatch,
  required DateTime? lastTouchUtc,
  SleepWindow window = const SleepWindow(),
}) {
  if (!clockSynced || liveMatch) return true;
  if (lastTouchUtc != null && nowUtc.difference(lastTouchUtc) < wakeDuration) {
    return true;
  }
  final paris = parisTime(nowUtc);
  final timeOfDay = Duration(hours: paris.hour, minutes: paris.minute);
  return !window.contains(timeOfDay);
}
