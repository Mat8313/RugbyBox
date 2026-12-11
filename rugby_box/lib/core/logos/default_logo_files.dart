/// Où garder les écussons : sur disque partout où `dart:io` existe (Pi,
/// PC), en mémoire sur le web.
///
/// Import conditionnel : la version web ne doit pas voir `dart:io`.
library;

export 'default_logo_files_web.dart'
    if (dart.library.io) 'default_logo_files_io.dart';
