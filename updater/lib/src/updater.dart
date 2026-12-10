import 'dart:io';

import 'release.dart';
import 'release_store.dart';

/// D'où viennent les versions (GitHub en vrai, un faux dans les tests).
abstract interface class ReleaseSource {
  Future<Release?> latest();
  Future<void> download(Release release, File file);
}

/// Déballe une archive `.tar.gz` dans un dossier.
abstract interface class Extractor {
  Future<void> extract(File archive, Directory into);
}

/// Le service systemd de l'app.
abstract interface class AppControl {
  Future<void> restart();
}

/// Le signal de vie que l'app donne après son premier affichage.
abstract interface class Heartbeat {
  /// Efface le dernier signal, avant de relancer l'app.
  Future<void> clear();

  /// Vrai si l'app a redonné signe de vie à temps.
  Future<bool> waitForSignal();
}

/// Les versions qui n'ont pas démarré : on ne les retente jamais, sinon la
/// box redémarrerait sur une version cassée chaque nuit.
class BadTags {
  BadTags(this.file);

  final File file;

  Set<String> read() => file.existsSync()
      ? {
          for (final line in file.readAsLinesSync())
            if (line.trim().isNotEmpty) line.trim(),
        }
      : {};

  void add(String tag) {
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('$tag\n', mode: FileMode.append, flush: true);
  }
}

/// Vrai pour une version publiée par GitHub Actions (tags `v…`), faux pour
/// une version posée à la main par `deploy.ps1` (`20261210-221500-ab522ad`).
bool isReleaseTag(String tag) => tag.startsWith('v');

/// Ce qu'a donné un passage de l'updater.
enum UpdateOutcome {
  /// La version active est déjà la dernière.
  upToDate,

  /// La dernière version a déjà échoué une fois : on ne la retente pas.
  skippedBad,

  /// La version active a été posée à la main : on la laisse.
  skippedManual,

  /// Nouvelle version installée, et l'app a donné signe de vie.
  installed,

  /// Nouvelle version muette : retour à la précédente.
  rolledBack,

  /// Première installation muette : rien vers quoi revenir, on la garde.
  installedWithoutSignal,

  /// Échec avant la bascule (réseau, archive) : rien n'a changé.
  failed,
}

/// Un passage complet : regarder la dernière release, l'installer à côté
/// de la version active, basculer, et revenir en arrière si l'app ne
/// redonne pas signe de vie.
class Updater {
  Updater({
    required this.source,
    required this.store,
    required this.extractor,
    required this.app,
    required this.heartbeat,
    required this.badTags,
    this.log = print,
    this.force = false,
  });

  final ReleaseSource source;
  final ReleaseStore store;
  final Extractor extractor;
  final AppControl app;
  final Heartbeat heartbeat;
  final BadTags badTags;

  /// Une ligne par étape : sur le Pi, la sortie standard va dans journald.
  final void Function(String message) log;

  /// Remplace aussi une version posée à la main (`--force`).
  final bool force;

  Future<UpdateOutcome> run() async {
    final current = store.currentTag();
    // Une version de développement ne doit pas disparaître dans la nuit.
    if (current != null && !isReleaseTag(current) && !force) {
      log(
        'Version $current posée à la main : pas de mise à jour '
        '(rugbybox-updater --force pour reprendre)',
      );
      return UpdateOutcome.skippedManual;
    }

    final Release release;
    try {
      release =
          await source.latest() ??
          (throw const FormatException('réponse de GitHub illisible'));
    } on Exception catch (error) {
      log('Dernière version introuvable : $error');
      return UpdateOutcome.failed;
    }

    final tag = release.tag;
    if (tag == current) {
      log('Déjà à jour ($tag)');
      return UpdateOutcome.upToDate;
    }
    if (badTags.read().contains(tag)) {
      log('Version $tag ignorée : elle n’a pas démarré la dernière fois');
      return UpdateOutcome.skippedBad;
    }

    try {
      await _install(release);
    } on Exception catch (error) {
      log('Installation de $tag abandonnée : $error');
      return UpdateOutcome.failed;
    }

    log('Bascule de ${current ?? 'rien'} vers $tag');
    await store.switchTo(tag);
    if (await _restartAndWait()) {
      await store.prune(keep: {tag, ?current});
      log('Version $tag installée');
      return UpdateOutcome.installed;
    }

    badTags.add(tag);
    if (current == null) {
      log('Version $tag muette, gardée faute de version précédente');
      return UpdateOutcome.installedWithoutSignal;
    }
    log('Version $tag muette : retour à $current');
    await store.switchTo(current);
    await _restartAndWait();
    return UpdateOutcome.rolledBack;
  }

  /// Télécharge, vérifie et déballe [release] dans son dossier, sans
  /// toucher à la version active. Lève une exception au moindre doute, et
  /// ne laisse alors rien derrière.
  Future<void> _install(Release release) async {
    final archive = File('${store.root.path}/$archiveName');
    final staging = store.stagingDir(release.tag);
    try {
      if (staging.existsSync()) staging.deleteSync(recursive: true);
      staging.createSync(recursive: true);
      await source.download(release, archive);
      await extractor.extract(archive, staging);
      if (!File('${staging.path}/run.sh').existsSync()) {
        throw const FormatException('archive sans run.sh');
      }
      store.adopt(release.tag);
    } finally {
      if (archive.existsSync()) archive.deleteSync();
      if (staging.existsSync()) staging.deleteSync(recursive: true);
    }
  }

  Future<bool> _restartAndWait() async {
    await heartbeat.clear();
    await app.restart();
    return heartbeat.waitForSignal();
  }
}
