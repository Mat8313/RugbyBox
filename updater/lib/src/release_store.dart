import 'dart:io';

/// Les versions de l'app installées sur le Pi :
///
/// ```text
/// /opt/rugbybox/
///   releases/<tag>/run.sh   une version complète par dossier
///   current -> releases/<tag>   la version que lance systemd
/// ```
///
/// Même disposition que `deploy.ps1` : une mise à jour à la main et une
/// mise à jour automatique se côtoient sans se gêner.
class ReleaseStore {
  ReleaseStore(this.root);

  final Directory root;

  Directory get _releases => Directory('${root.path}/releases');
  Link get _current => Link('${root.path}/current');

  Directory _dirOf(String tag) => Directory('${_releases.path}/$tag');

  /// Le tag de la version active, ou `null` sans lien `current`.
  String? currentTag() {
    if (!_current.existsSync()) return null;
    final target = _current.targetSync().replaceAll(r'\', '/');
    return target.split('/').where((part) => part.isNotEmpty).last;
  }

  bool has(String tag) => _dirOf(tag).existsSync();

  /// Fait pointer `current` vers [tag], d'un seul coup : un nouveau lien
  /// est créé à côté puis renommé par-dessus l'ancien. À aucun moment
  /// `current` n'est absent, même si le courant est coupé pendant la
  /// bascule.
  Future<void> switchTo(String tag) async {
    if (!has(tag)) throw StateError('Version $tag absente');
    final next = Link('${root.path}/current.new');
    if (next.existsSync()) await next.delete();
    await next.create(_dirOf(tag).absolute.path);
    await next.rename(_current.path);
  }

  /// Le dossier où préparer [tag] avant de le ranger avec [adopt] : une
  /// version à moitié extraite ne porte jamais son vrai nom.
  Directory stagingDir(String tag) => Directory('${_releases.path}/.tmp-$tag');

  /// Range la version préparée dans [stagingDir] sous son vrai nom, en
  /// remplaçant une copie laissée par un essai précédent.
  void adopt(String tag) {
    final target = _dirOf(tag);
    if (target.existsSync()) target.deleteSync(recursive: true);
    stagingDir(tag).renameSync(target.path);
  }

  /// Supprime toutes les versions sauf celles de [keep] (la nouvelle et
  /// celle qu'elle remplace, pour pouvoir revenir en arrière), ainsi que
  /// les préparations abandonnées.
  Future<void> prune({required Set<String> keep}) async {
    if (!_releases.existsSync()) return;
    await for (final entry in _releases.list()) {
      final name = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (!keep.contains(name)) await entry.delete(recursive: true);
    }
  }
}
