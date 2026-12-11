import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:rugby_box/core/display/sysfs_backlight.dart';

void main() {
  late Directory root;
  setUp(() {
    root = Directory.systemTemp.createTempSync('rugbybox_backlight');
    addTearDown(() => root.deleteSync(recursive: true));
  });

  File screen({required String brightness, String max = '31'}) {
    final device = Directory('${root.path}/panel_backlight@1')..createSync();
    File('${device.path}/max_brightness').writeAsStringSync('$max\n');
    return File('${device.path}/brightness')
      ..writeAsStringSync('$brightness\n');
  }

  test('éteint puis rallume à la luminosité d’avant', () async {
    final brightness = screen(brightness: '15');
    final backlight = SysfsBacklight.detect(root)!;

    await backlight.setOn(false);
    expect(brightness.readAsStringSync(), '0');
    await backlight.setOn(true);
    expect(brightness.readAsStringSync(), '15');
  });

  test('écran éteint au démarrage : rallume au maximum', () async {
    final brightness = screen(brightness: '0', max: '31');

    await SysfsBacklight.detect(root)!.setOn(true);

    expect(brightness.readAsStringSync(), '31');
  });

  test('une luminosité de 1 est gardée telle quelle', () async {
    final brightness = screen(brightness: '1');
    final backlight = SysfsBacklight.detect(root)!;

    await backlight.setOn(false);
    await backlight.setOn(true);

    expect(brightness.readAsStringSync(), '1');
  });

  test('un écran illisible est noté dans le journal', () {
    screen(brightness: 'abc');
    final records = <LogRecord>[];
    final sub = Logger.root.onRecord.listen(records.add);
    addTearDown(sub.cancel);

    expect(SysfsBacklight.detect(root), isNull);
    expect(records.single.level, Level.INFO);
    expect(records.single.loggerName, 'Backlight');
  });

  test('pas d’écran, ou fichiers illisibles : null', () {
    expect(SysfsBacklight.detect(root), isNull);
    expect(SysfsBacklight.detect(Directory('${root.path}/absent')), isNull);
    screen(brightness: 'abc');
    expect(SysfsBacklight.detect(root), isNull);
  });

  test('une écriture refusée est notée, sans lever', () async {
    final brightness = screen(brightness: '15');
    final backlight = SysfsBacklight.detect(root)!;
    brightness.deleteSync();
    Directory(brightness.path).createSync(); // écrire dedans échouera
    final records = <LogRecord>[];
    final sub = Logger.root.onRecord.listen(records.add);
    addTearDown(sub.cancel);

    await backlight.setOn(false);

    expect(records.single.level, Level.WARNING);
    expect(records.single.loggerName, 'Backlight');
  });
}
