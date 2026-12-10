import 'dart:convert';

/// Range des documents JSON sous un nom (`'reglages'`, `'classement_…'`)
/// et les rend tels quels.
///
/// Sert à ce qui doit survivre à un redémarrage : réglages, dernier
/// classement connu. Une lecture ne lève jamais : un document absent ou
/// abîmé rend `null`, l'appelant repart alors des valeurs par défaut.
abstract interface class JsonStore {
  /// Le document [name], ou `null` s'il n'existe pas ou est illisible.
  Future<Object?> read(String name);

  /// Remplace le document [name] par [json] (maps, listes, textes,
  /// nombres, booléens, `null`).
  Future<void> write(String name, Object? json);
}

/// Store en mémoire : pour les tests, et pour le web où il n'y a pas de
/// fichiers. Tout est perdu à l'arrêt.
class MemoryJsonStore implements JsonStore {
  final Map<String, String> _documents = {};

  // On garde le texte encodé : chaque lecture rend une copie neuve, comme
  // le ferait un fichier.
  @override
  Future<Object?> read(String name) async {
    final text = _documents[name];
    return text == null ? null : jsonDecode(text);
  }

  @override
  Future<void> write(String name, Object? json) async {
    _documents[name] = jsonEncode(json);
  }
}
