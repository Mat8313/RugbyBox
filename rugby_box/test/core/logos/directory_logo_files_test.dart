import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/logos/directory_logo_files.dart';

void main() {
  late Directory root;
  late DirectoryLogoFiles files;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('logos_test');
    // Un sous-dossier pas encore créé, comme au premier démarrage.
    files = DirectoryLogoFiles(Directory('${root.path}/logos'));
  });

  tearDown(() => root.delete(recursive: true));

  final bytes = Uint8List.fromList([1, 2, 3]);

  test('rien avant la première écriture', () async {
    expect(await files.read('25986'), isNull);
  });

  test('relit ce qu’il a écrit, dans <id>.png', () async {
    await files.write('25986', bytes);

    expect(await files.read('25986'), bytes);
    expect(File('${root.path}/logos/25986.png').existsSync(), isTrue);
  });

  test('ne laisse pas de fichier temporaire', () async {
    await files.write('25986', bytes);

    final names = Directory('${root.path}/logos')
        .listSync()
        .map((entry) => entry.uri.pathSegments.last);
    expect(names, ['25986.png']);
  });

  test('un fichier vide (coupure) compte comme absent', () async {
    await Directory('${root.path}/logos').create();
    await File('${root.path}/logos/25986.png').writeAsBytes([]);

    expect(await files.read('25986'), isNull);
  });
}
