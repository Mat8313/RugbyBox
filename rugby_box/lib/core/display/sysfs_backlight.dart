import 'dart:io';

import 'package:logging/logging.dart';

import 'backlight.dart';

final _log = Logger('Backlight');

/// Le rétroéclairage par `/sys/class/backlight/<écran>/brightness`.
///
/// Sur le Pi, ce fichier appartient au groupe `video`, dont fait partie
/// l'utilisateur du service : pas besoin de root. Le niveau « allumé » est
/// celui trouvé au démarrage (ou le maximum, si l'écran était éteint).
class SysfsBacklight implements Backlight {
  SysfsBacklight._(this._brightness, this._onLevel);

  final File _brightness;
  final int _onLevel;

  /// Le premier écran de [root] (`/sys/class/backlight`), ou `null` s'il
  /// n'y en a pas ou s'il est illisible.
  static SysfsBacklight? detect(Directory root) {
    try {
      // Les écrans de sysfs sont des liens : listSync les suit (Directory).
      final device = root.listSync().whereType<Directory>().firstOrNull;
      if (device == null) return null;
      final brightness = File('${device.path}/brightness');
      final current = int.parse(brightness.readAsStringSync().trim());
      final max = int.parse(
        File('${device.path}/max_brightness').readAsStringSync().trim(),
      );
      return SysfsBacklight._(brightness, current > 0 ? current : max);
    } on Exception catch (error) {
      _log.info('Pas de rétroéclairage à piloter', error);
      return null;
    }
  }

  @override
  Future<void> setOn(bool on) async {
    try {
      await _brightness.writeAsString('${on ? _onLevel : 0}');
    } on Exception catch (error) {
      _log.warning('Rétroéclairage impossible à régler', error);
    }
  }
}
