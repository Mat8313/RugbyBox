import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';

import 'json_store.dart';

final _log = Logger('FileJsonStore');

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

  @override
  Future<void> write(String name, Object? json) async {
    await directory.create(recursive: true);
    final file = _file(name);
    final temporary = File('${file.path}.tmp');
    // `flush: true` force l'écriture sur la carte avant le renommage.
    await temporary.writeAsString(jsonEncode(json), flush: true);
    await temporary.rename(file.path);
  }
}
