/// L'oubli du Wi-Fi de l'app : par le script root sur le Pi, aucun ailleurs.
library;

export 'default_wifi_forget_web.dart'
    if (dart.library.io) 'default_wifi_forget_io.dart';
