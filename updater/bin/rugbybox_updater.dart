import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:rugbybox_updater/src/config.dart';
import 'package:rugbybox_updater/src/github_releases.dart';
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
    final outcome = await Updater(
      source: GitHubReleases(client, repository: config.repository),
      store: ReleaseStore(Directory(config.installRoot)),
      extractor: const TarExtractor(),
      app: SystemdApp(),
      heartbeat: heartbeat,
      badTags: BadTags(File(config.badTagsFile)),
      force: arguments.contains('--force'),
    ).run();
    exitCode = exitCodeFor(outcome);
  } finally {
    client.close();
  }
}
