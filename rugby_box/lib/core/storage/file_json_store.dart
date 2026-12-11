import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';

import 'json_store.dart';

final _log = Logger('FileJsonStore');

/// La dernière écriture lancée, par chemin de fichier. Hors de la classe :
/// deux `FileJsonStore` sur le même dossier partagent la file.
final _pendingWrites = <String, Future<void>>{};

/// Store sur disque : un fichier `<nom>.json` par document dans [directory].
///
/// La box est débranchée sans prévenir : une écriture passe par un fichier
/// temporaire, puis un renommage. Le renommage est atomique : après une
/// coupure, on retrouve l'ancien document ou le nouveau, jamais un mélange.
class const FileJsonStore(final Directory directory) implements JsonStore {
  File _file(String name) => File('${directory.path}/$name.json');

  @override
  Future<Object?> read(String name) async {
    final file = _file(name);
    try {
      return jsonDecode(await file.readAsString());
    } on PathNotFoundException {
      return null; // jamais écrit : cas normal au premier démarrage
    } on Exception catch (error) {
      // FormatException (JSON tronqué) ou FileSystemException : on repart
      // des valeurs par défaut plutôt que de bloquer le démarrage.
      _log.warning('${file.path} illisible, ignoré', error);
      return null;
    }
  }

  /// Écrit [json] après les écritures déjà en cours du même document :
  /// deux écritures simultanées se disputeraient le même `.tmp` (vu sur le
  /// Pi, quand deux pages demandent le même classement). La dernière
  /// demandée gagne.
  @override
  Future<void> write(String name, Object? json) {
    final path = _file(name).path;
    final previous = _pendingWrites[path] ?? Future<void>.value();
    // Une écriture ratée ne bloque pas les suivantes.
    final next = previous
        .then<void>((_) {}, onError: (Object _) {})
        .then((_) => _writeNow(name, json));
    _pendingWrites[path] = next;
    next.whenComplete(() {
      if (identical(_pendingWrites[path], next)) {
        _pendingWrites.remove(path);
      }
    }).ignore();
    return next;
  }

  Future<void> _writeNow(String name, Object? json) async {
    await directory.create(recursive: true);
    final file = _file(name);
    final temporary = File('${file.path}.tmp');
    // `flush: true` force l'écriture sur la carte avant le renommage.
    await temporary.writeAsString(jsonEncode(json), flush: true);
    await temporary.rename(file.path);
  }
}
