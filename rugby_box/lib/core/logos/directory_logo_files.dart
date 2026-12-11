import 'dart:io';
import 'dart:typed_data';

import 'team_logos.dart';

/// Les écussons dans un dossier de la carte : un fichier `<id>.png` par
/// équipe.
///
/// Comme pour les réglages, une écriture passe par un fichier temporaire
/// puis un renommage atomique : une coupure ne laisse jamais une image à
/// moitié écrite. On peut aussi y déposer à la main l'écusson d'un club
/// qu'ESPN n'a pas (Bayonne, Perpignan, Vannes), hors du dépôt.
class const DirectoryLogoFiles(final Directory directory) implements LogoFiles {
  File _file(String teamId) => File('${directory.path}/$teamId.png');

  @override
  Future<Uint8List?> read(String teamId) async {
    try {
      final bytes = await _file(teamId).readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } on PathNotFoundException {
      return null;
    }
  }

  @override
  Future<void> write(String teamId, Uint8List bytes) async {
    await directory.create(recursive: true);
    final file = _file(teamId);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsBytes(bytes, flush: true);
    await temporary.rename(file.path);
  }
}
