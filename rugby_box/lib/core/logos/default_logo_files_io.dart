import 'dart:io';

import '../storage/state_directory.dart';
import 'directory_logo_files.dart';
import 'team_logos.dart';

/// Pi et PC : le dossier `logos/` du dossier d'état.
LogoFiles createDefaultLogoFiles() {
  final path = stateDirectoryPath(Platform.environment);
  return path == null
      ? MemoryLogoFiles()
      : DirectoryLogoFiles(Directory('$path/logos'));
}
