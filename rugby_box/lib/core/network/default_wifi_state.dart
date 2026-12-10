/// La lecture de l'état du Wi-Fi : le fichier du callback de comitup là où
/// il y a des fichiers, toujours « inconnu » sur le web.
library;

export 'default_wifi_state_web.dart'
    if (dart.library.io) 'default_wifi_state_io.dart';
