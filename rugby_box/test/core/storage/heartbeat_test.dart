import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:rugby_box/core/storage/heartbeat.dart';
import 'package:rugby_box/core/storage/json_store.dart';

class _BrokenStore implements JsonStore {
  @override
  Future<Object?> read(String name) async => null;

  @override
  Future<void> write(String name, Object? json) async =>
      throw const FileSystemLikeException();
}

class FileSystemLikeException implements Exception {
  const FileSystemLikeException();
}

void main() {
  test('écrit le document heartbeat, lu par l’updater', () async {
    final store = MemoryJsonStore();

    await writeHeartbeat(store);

    expect(heartbeatDocument, 'heartbeat');
    expect(await store.read('heartbeat'), {'alive': true});
  });

  test('une carte en panne ne fait pas tomber l’app : un warning', () async {
    final records = <LogRecord>[];
    final sub = Logger.root.onRecord.listen(records.add);
    addTearDown(sub.cancel);

    await writeHeartbeat(_BrokenStore());

    expect(records.single.level, Level.WARNING);
    expect(records.single.loggerName, 'Heartbeat');
  });
}
