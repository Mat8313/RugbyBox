/// La vérification de l'horloge de l'app : celle de systemd là où il y a
/// des fichiers, toujours vraie sur le web.
library;

export 'default_clock_sync_web.dart'
    if (dart.library.io) 'default_clock_sync_io.dart';
