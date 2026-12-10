/// Où ranger ce qui doit survivre à un redémarrage (réglages, cache).
library;

/// Le dossier d'état d'après les variables d'environnement [environment],
/// ou `null` si aucune ne convient.
///
/// Sur le Pi, l'unité systemd déclare `StateDirectory=rugbybox` : systemd
/// crée le dossier, le donne à l'utilisateur du service, et passe son
/// chemin dans `STATE_DIRECTORY` (plusieurs chemins séparés par `:` s'il
/// y en a plusieurs). Sur le PC, `~/.rugbybox`.
String? stateDirectoryPath(Map<String, String> environment) {
  String? nonEmpty(String key) {
    final value = environment[key];
    return value == null || value.isEmpty ? null : value;
  }

  final fromSystemd = nonEmpty('STATE_DIRECTORY');
  if (fromSystemd != null) return fromSystemd.split(':').first;

  final home = nonEmpty('HOME') ?? nonEmpty('USERPROFILE');
  return home == null ? null : '$home/.rugbybox';
}
