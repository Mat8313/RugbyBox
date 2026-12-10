/// Nom de l'archive de l'app attachée à chaque release GitHub.
const archiveName = 'rugbybox-arm64.tar.gz';

/// Nom du fichier d'empreinte (format de `sha256sum`) qui l'accompagne.
const checksumName = '$archiveName.sha256';

/// Une version publiée de l'app : son tag et où la télécharger.
class Release {
  const Release({
    required this.tag,
    required this.archiveUrl,
    required this.checksumUrl,
  });

  /// Tag Git (`v2026.12.11`) : sert aussi de nom de dossier sur le Pi.
  final String tag;
  final Uri archiveUrl;
  final Uri checksumUrl;
}

/// Lit la réponse de `GET /repos/{owner}/{repo}/releases/latest`, ou rend
/// `null` si elle est abîmée ou s'il manque l'archive ou son empreinte.
///
/// Le tag devient un nom de dossier : un tag qui pourrait sortir du dossier
/// des versions (`..`, `/`) ou écraser le lien `current` est refusé.
Release? parseRelease(Object? json) {
  if (json is! Map) return null;
  final tag = json['tag_name'];
  final assets = json['assets'];
  if (tag is! String || !_isSafeTag(tag) || assets is! List) return null;

  Uri? urlOf(String name) {
    for (final asset in assets) {
      if (asset is Map && asset['name'] == name) {
        final url = asset['browser_download_url'];
        return url is String ? Uri.tryParse(url) : null;
      }
    }
    return null;
  }

  final archive = urlOf(archiveName);
  final checksum = urlOf(checksumName);
  if (archive == null || checksum == null) return null;
  return Release(tag: tag, archiveUrl: archive, checksumUrl: checksum);
}

bool _isSafeTag(String tag) =>
    tag.isNotEmpty &&
    tag != '.' &&
    tag != '..' &&
    tag != 'current' &&
    !tag.contains('/') &&
    !tag.contains(r'\');

/// L'empreinte SHA-256 (64 caractères hexadécimaux, en minuscules) lue dans
/// un fichier au format de `sha256sum` (« empreinte  nom »), ou `null`.
String? parseChecksum(String text) {
  final first = text.trim().split(RegExp(r'\s+')).first.toLowerCase();
  return RegExp(r'^[0-9a-f]{64}$').hasMatch(first) ? first : null;
}
