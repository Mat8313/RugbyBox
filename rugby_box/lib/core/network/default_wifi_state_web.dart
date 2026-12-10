import 'wifi_state.dart';

/// Web : pas de comitup.
WifiStateReader createDefaultWifiStateReader({String path = wifiStateFile}) =>
    () async => WifiState.unknown;
