/// Le rétroéclairage de l'app : celui de sysfs sur le Pi, aucun ailleurs.
library;

export 'default_backlight_web.dart'
    if (dart.library.io) 'default_backlight_io.dart';
