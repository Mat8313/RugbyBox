import 'package:logging/logging.dart';

import 'json_store.dart';

/// Nom du signal de vie dans le dossier d'état : `heartbeat.json`, que
/// l'updater (`updater/`) attend après chaque mise à jour.
const heartbeatDocument = 'heartbeat';

final _log = Logger('Heartbeat');

/// Dit à l'updater que cette version démarre et affiche : sans ce signal
/// dans les 90 s qui suivent une mise à jour, il revient à la version
/// précédente.
///
/// Ne lève jamais : une carte en lecture seule ne doit pas arrêter l'app
/// (au pire, l'updater croira la version cassée et reviendra en arrière).
Future<void> writeHeartbeat(JsonStore store) async {
  try {
    await store.write(heartbeatDocument, {'alive': true});
  } on Exception catch (error) {
    _log.warning('Signal de vie impossible à écrire', error);
  }
}
