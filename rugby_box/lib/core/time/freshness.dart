/// Âge d'une donnée en mots, pour « Mis à jour il y a 12 min ».
///
/// Arrondi vers le bas (12 min 50 s → « 12 min ») : on ne prétend jamais
/// plus frais que la réalité. Un âge négatif (horloge recalée par NTP)
/// compte pour zéro.
String ageLabel(Duration age) {
  if (age.inMinutes < 1) return "à l'instant";
  if (age.inHours < 1) return 'il y a ${age.inMinutes} min';
  if (age.inDays < 1) return 'il y a ${age.inHours} h';
  return 'il y a ${age.inDays} j';
}

/// La plus récente des heures connues, ou `null` si aucune ne l'est.
DateTime? latestOf(Iterable<DateTime?> times) {
  DateTime? latest;
  for (final time in times) {
    if (time != null && (latest == null || time.isAfter(latest))) {
      latest = time;
    }
  }
  return latest;
}
