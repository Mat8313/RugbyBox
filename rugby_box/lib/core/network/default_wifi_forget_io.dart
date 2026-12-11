import 'dart:io';

import 'command_wifi_forget.dart';
import 'wifi_forget.dart';

/// Pi : le script posé par `install.sh` ; PC : rien (pas de script).
WifiForget createDefaultWifiForget({String script = forgetWifiScript}) =>
    File(script).existsSync() ? CommandWifiForget() : const NoWifiForget();
