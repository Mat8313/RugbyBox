import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/network/default_wifi_state_io.dart';
import 'package:rugby_box/core/network/wifi_state.dart';

void main() {
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('rugbybox_wifi');
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  test('lit le fichier écrit par le callback de comitup', () async {
    final file = File('${dir.path}/state')..writeAsStringSync('HOTSPOT\n');
    final read = createDefaultWifiStateReader(path: file.path);

    expect(await read(), WifiState.hotspot);
    file.writeAsStringSync('CONNECTED\n');
    expect(await read(), WifiState.connected);
  });

  test('inconnu sans fichier (PC, comitup absent)', () async {
    final read = createDefaultWifiStateReader(path: '${dir.path}/absent');

    expect(await read(), WifiState.unknown);
  });

  test('lit par défaut le fichier partagé avec le callback', () async {
    // Sur le PC, ce fichier n'existe pas : état inconnu, sans lever.
    expect(await createDefaultWifiStateReader()(), WifiState.unknown);
  });
}
