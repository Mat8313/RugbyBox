import 'updater.dart';

/// Où sont les choses sur le Pi. Tout se change par variable
/// d'environnement (dans le service systemd), sans recompiler.
class UpdaterConfig {
  const UpdaterConfig({
    required this.repository,
    required this.installRoot,
    required this.heartbeatFile,
    required this.badTagsFile,
  });

  factory UpdaterConfig.fromEnvironment(Map<String, String> env) {
    String read(String name, String fallback) {
      final value = env[name];
      return value == null || value.isEmpty ? fallback : value;
    }

    final state = read('STATE_DIRECTORY', '/var/lib/rugbybox-updater');
    return UpdaterConfig(
      repository: read('RUGBYBOX_REPOSITORY', 'Mat8313/RugbyBox'),
      installRoot: read('RUGBYBOX_ROOT', '/opt/rugbybox'),
      heartbeatFile: read(
        'RUGBYBOX_HEARTBEAT',
        '/var/lib/rugbybox/heartbeat.json',
      ),
      badTagsFile: '$state/mauvaises_versions.txt',
    );
  }

  /// Dépôt GitHub public, `propriétaire/dépôt`.
  final String repository;

  /// Dossier des versions et du lien `current`.
  final String installRoot;

  /// Signal de vie écrit par l'app (dans son `StateDirectory`).
  final String heartbeatFile;

  /// Versions qui n'ont pas démarré.
  final String badTagsFile;
}

/// Code de sortie du programme : 1 quand quelqu'un devrait regarder les
/// journaux (le service apparaît alors en échec dans `systemctl --failed`).
int exitCodeFor(UpdateOutcome outcome) => switch (outcome) {
  UpdateOutcome.upToDate ||
  UpdateOutcome.installed ||
  UpdateOutcome.skippedBad ||
  UpdateOutcome.skippedManual => 0,
  UpdateOutcome.rolledBack ||
  UpdateOutcome.installedWithoutSignal ||
  UpdateOutcome.failed => 1,
};
