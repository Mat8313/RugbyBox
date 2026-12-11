import 'dart:async';
import 'dart:io';

import 'updater.dart';

/// Lance une commande ; remplaçable dans les tests.
typedef RunProcess = Future<ProcessResult> Function(
  String executable,
  List<String> arguments,
);

/// Déballe avec le `tar` du système (présent sur Pi OS Lite), puis donne
/// les fichiers au propriétaire du dossier des versions.
///
/// L'updater tourne en root : sans ce `chown`, `deploy.ps1` (utilisateur
/// `rugby`, sans mot de passe sudo) ne pourrait plus faire le ménage.
class TarExtractor implements Extractor {
  const TarExtractor({this.run = Process.run});

  final RunProcess run;

  @override
  Future<void> extract(File archive, Directory into) async {
    await _check('tar', ['-xzf', archive.path, '-C', into.path]);
    await _check('chown', ['-R', '--reference=${into.parent.path}', into.path]);
  }

  Future<void> _check(String executable, List<String> arguments) async {
    final result = await run(executable, arguments);
    if (result.exitCode != 0) {
      throw ProcessException(
        executable,
        arguments.take(2).toList(),
        '${result.stderr}',
        result.exitCode,
      );
    }
  }
}

/// Relance le service de l'app avec `systemctl`.
///
/// Ne lève jamais : un échec est noté, et c'est l'absence de signal de vie
/// qui décidera du retour en arrière.
class SystemdApp implements AppControl {
  SystemdApp({this.run = Process.run, this.log = print});

  final RunProcess run;
  final void Function(String message) log;

  static const service = 'rugbybox.service';

  @override
  Future<void> restart() async {
    try {
      final result = await run('systemctl', ['restart', service]);
      if (result.exitCode != 0) {
        log('systemctl restart $service a échoué : ${result.stderr}');
      }
    } on ProcessException catch (error) {
      log('systemctl introuvable : $error');
    }
  }
}

/// Le signal de vie : un fichier que l'app écrit après son premier
/// affichage (`/var/lib/rugbybox/heartbeat.json`).
///
/// On l'efface avant de relancer l'app, puis on attend qu'il réapparaisse :
/// pas de comparaison d'heures, fragile sur un Pi dont l'horloge peut être
/// fausse au démarrage.
class FileHeartbeat implements Heartbeat {
  FileHeartbeat(
    this.file, {
    this.timeout = const Duration(seconds: 90),
    this.pollEvery = const Duration(seconds: 2),
  });

  final File file;

  /// Le temps laissé à l'app pour démarrer, charger et afficher.
  final Duration timeout;
  final Duration pollEvery;

  @override
  Future<void> clear() async {
    if (file.existsSync()) await file.delete();
  }

  @override
  Future<bool> waitForSignal() async {
    final watch = Stopwatch()..start();
    while (watch.elapsed < timeout) {
      if (file.existsSync()) return true;
      await Future<void>.delayed(pollEvery);
    }
    return file.existsSync();
  }
}
