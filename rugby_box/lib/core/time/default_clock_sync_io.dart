import 'dart:io';

import 'clock_sync.dart';

/// Pi et PC : regarde les fichiers de systemd-timesyncd.
ClockSyncCheck createDefaultClockSyncCheck() =>
    () => isSystemdClockSynced(
      exists: (path) =>
          FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound,
    );
