import 'dart:io';

import 'wifi_state.dart';

/// Pi et PC : lit [path] (absent sur le PC : état inconnu).
WifiStateReader createDefaultWifiStateReader({String path = wifiStateFile}) =>
    () async {
      try {
        return parseWifiState(await File(path).readAsString());
      } on FileSystemException {
        return WifiState.unknown;
      }
    };
