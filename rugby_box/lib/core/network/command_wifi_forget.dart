import 'dart:io';

import 'package:logging/logging.dart';

import 'wifi_forget.dart';

final _log = Logger('WifiForget');

/// Le script root posé par `install.sh`. L'app tourne sous `rugby` : elle
/// le lance par `sudo -n`, autorisé pour ce seul fichier (sudoers), sans
/// argument. Il oublie les réseaux et relance comitup.
const forgetWifiScript = '/usr/local/lib/rugbybox/oublier-wifi.sh';

/// Lance une commande et rend son code de sortie.
typedef CommandRunner = Future<int> Function(String exe, List<String> args);

Future<int> _runProcess(String exe, List<String> args) async =>
    (await Process.run(exe, args)).exitCode;

/// L'oubli du Wi-Fi sur le Pi : `sudo -n` [forgetWifiScript].
///
/// `-n` : jamais de demande de mot de passe. Sans la règle sudoers, sudo
/// échoue tout de suite au lieu d'attendre une saisie impossible.
class CommandWifiForget implements WifiForget {
  CommandWifiForget({this.run = _runProcess});

  /// Le lanceur de commandes ; remplacé dans les tests.
  final CommandRunner run;

  @override
  Future<bool> forgetNetworks() async {
    try {
      final code = await run('sudo', ['-n', forgetWifiScript]);
      if (code == 0) {
        _log.info('Wi-Fi retenus oubliés');
        return true;
      }
      _log.warning('Wi-Fi non oubliés (code $code)');
    } on Exception catch (error) {
      _log.warning('Wi-Fi non oubliés', error);
    }
    return false;
  }
}
