import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:rugbybox_updater/src/config.dart';
import 'package:rugbybox_updater/src/github_releases.dart';
import 'package:rugbybox_updater/src/monitoring.dart';
import 'package:rugbybox_updater/src/release_store.dart';
import 'package:rugbybox_updater/src/system.dart';
import 'package:rugbybox_updater/src/updater.dart';

/// Un passage de mise à jour, lancé chaque nuit par
/// `rugbybox-updater.timer` (voir `deploy/`).
///
/// `--force` remplace aussi une version posée à la main par `deploy.ps1`.
Future<void> main(List<String> arguments) async {
  final config = UpdaterConfig.fromEnvironment(Platform.environment);
  final client = http.Client();
  try {
    final heartbeat = FileHeartbeat(File(config.heartbeatFile));
    final store = ReleaseStore(Directory(config.installRoot));
    final outcome = await Updater(
      source: GitHubReleases(client, repository: config.repository),
      store: store,
      extractor: const TarExtractor(),
      app: SystemdApp(),
      heartbeat: heartbeat,
      badTags: BadTags(File(config.badTagsFile)),
      force: arguments.contains('--force'),
    ).run();
    exitCode = exitCodeFor(outcome);
    // Après le passage : la version active est celle qu'on annonce.
    await Monitor.fromConfig(
      client,
      config,
    ).report(outcome, store.currentTag());
  } finally {
    client.close();
  }
}
