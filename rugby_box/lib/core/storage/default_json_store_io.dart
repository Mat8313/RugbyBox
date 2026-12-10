import 'dart:io';

import 'file_json_store.dart';
import 'json_store.dart';
import 'state_directory.dart';

/// Pi et PC : un fichier par document dans le dossier d'état.
JsonStore createDefaultJsonStore() {
  final path = stateDirectoryPath(Platform.environment);
  return path == null ? MemoryJsonStore() : FileJsonStore(Directory(path));
}
