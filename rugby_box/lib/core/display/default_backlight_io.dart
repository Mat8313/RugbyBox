import 'dart:io';

import 'backlight.dart';
import 'sysfs_backlight.dart';

/// Pi : le premier écran de `/sys/class/backlight` ; PC : aucun.
Backlight createDefaultBacklight() =>
    SysfsBacklight.detect(Directory('/sys/class/backlight')) ??
    const NoBacklight();
