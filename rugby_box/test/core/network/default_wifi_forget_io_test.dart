import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/network/command_wifi_forget.dart';
import 'package:rugby_box/core/network/default_wifi_forget_io.dart';
import 'package:rugby_box/core/network/wifi_forget.dart';

void main() {
  test('avec le script (Pi) : passe par sudo', () {
    final dir = Directory.systemTemp.createTempSync('wifi_forget');
    addTearDown(() => dir.deleteSync(recursive: true));
    final script = File('${dir.path}/oublier-wifi.sh')..writeAsStringSync('');

    expect(
      createDefaultWifiForget(script: script.path),
      isA<CommandWifiForget>(),
    );
  });

  test('sans le script (PC) : rien à oublier', () {
    expect(
      createDefaultWifiForget(script: '/nulle/part/oublier-wifi.sh'),
      isA<NoWifiForget>(),
    );
  });

  test('cherche par défaut le script posé par install.sh', () {
    expect(
      createDefaultWifiForget(),
      File(forgetWifiScript).existsSync()
          ? isA<CommandWifiForget>()
          : isA<NoWifiForget>(),
    );
  });
}
