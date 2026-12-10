/// Le store de l'app : sur disque partout où `dart:io` existe (Pi, PC), en
/// mémoire sur le web.
///
/// Import conditionnel : la version web ne doit pas voir `dart:io`, sinon
/// la cible `web/` (débogage) ne compile plus.
library;

export 'default_json_store_web.dart'
    if (dart.library.io) 'default_json_store_io.dart';
