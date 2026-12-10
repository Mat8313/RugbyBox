import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Dossier que systemd-timesyncd crée quand il tourne.
const timesyncDirectory = '/run/systemd/timesync';

/// Fichier que systemd-timesyncd crée à sa première synchro NTP réussie
/// depuis le démarrage. `/run` est en mémoire : il disparaît à l'arrêt.
const timesyncSyncedFile = '$timesyncDirectory/synchronized';

/// Vrai si l'horloge a été réglée par NTP depuis le démarrage.
///
/// Le Pi n'a pas d'horloge matérielle : au démarrage, timesyncd remet
/// l'heure du dernier arrêt. Elle est plausible (on passe
/// `isClockPlausible`) mais fausse de plusieurs jours : l'app demanderait le
/// mauvais jour. Sur une machine sans timesyncd (PC Windows), on fait
/// confiance à l'horloge.
///
/// [exists] dit si un chemin existe : `File/Directory.existsSync` dans
/// l'app, une fonction écrite à la main dans les tests.
bool isSystemdClockSynced({required bool Function(String path) exists}) =>
    !exists(timesyncDirectory) || exists(timesyncSyncedFile);

/// Vérification de l'horloge, appelée à chaque chargement des matchs.
typedef ClockSyncCheck = bool Function();

/// Toujours vrai par défaut (tests, web) : `bootstrap()` fournit la vraie
/// vérification sur les machines qui ont des fichiers.
final clockSyncCheckProvider = Provider<ClockSyncCheck>(
  (ref) =>
      () => true,
);

/// L'heure UTC courante, pour les libellés (« Demain »). Remplaçable dans
/// les tests widget.
final clockProvider = Provider<DateTime Function()>(
  (ref) =>
      () => DateTime.now().toUtc(),
);
