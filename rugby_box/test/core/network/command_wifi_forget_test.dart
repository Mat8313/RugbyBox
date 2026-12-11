import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:rugby_box/core/network/command_wifi_forget.dart';

void main() {
  late List<String> calls;
  late List<String> messages;

  setUp(() {
    calls = [];
    messages = [];
    final subscription = Logger.root.onRecord.listen(
      (record) => messages.add('${record.level.name} ${record.message}'),
    );
    addTearDown(subscription.cancel);
  });

  CommandWifiForget answering(Future<int> Function() result) =>
      CommandWifiForget(
        run: (exe, args) {
          calls.add([exe, ...args].join(' '));
          return result();
        },
      );

  test('le script posé par install.sh, sans argument', () {
    expect(forgetWifiScript, '/usr/local/lib/rugbybox/oublier-wifi.sh');
  });

  test(
    'lance le script par sudo, sans jamais demander de mot de passe',
    () async {
      expect(await answering(() async => 0).forgetNetworks(), isTrue);

      expect(calls, ['sudo -n /usr/local/lib/rugbybox/oublier-wifi.sh']);
      expect(messages, ['INFO Wi-Fi retenus oubliés']);
    },
  );

  test('un code d’erreur (sudo refusé, nmcli en panne) : faux, noté', () async {
    expect(await answering(() async => 1).forgetNetworks(), isFalse);

    expect(messages, ['WARNING Wi-Fi non oubliés (code 1)']);
  });

  test('sudo introuvable : faux, noté, sans lever', () async {
    final forget = answering(
      () async => throw const ProcessException('sudo', [], 'introuvable'),
    );

    expect(await forget.forgetNetworks(), isFalse);
    expect(messages, ['WARNING Wi-Fi non oubliés']);
  });

  test('lance vraiment une commande par défaut', () async {
    // Sur le PC, sudo n'existe pas (ou refuse) : jamais vrai, jamais d'erreur.
    expect(await CommandWifiForget().forgetNetworks(), isFalse);
  });
}
