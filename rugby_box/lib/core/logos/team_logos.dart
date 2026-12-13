import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

final _log = Logger('TeamLogos');

/// L'écusson d'une équipe chez ESPN, d'après son id (PNG de 500 px).
///
/// Les écussons sont des marques des clubs : ils ne vont jamais dans le
/// dépôt (public). La box les télécharge et les garde sur sa carte.
Uri espnLogoUri(String teamId) =>
    Uri.https('a.espncdn.com', '/i/teamlogos/rugby/teams/500/$teamId.png');

/// Les écussons qu'ESPN n'a pas, chez TheSportsDB (images publiques, sans
/// clé), par id ESPN.
///
/// Relevés le 11/12/2026 sur les 77 équipes des 10 compétitions : 13 sans
/// écusson chez ESPN, 12 retrouvées ici. Vannes n'est nulle part : son
/// écusson se dépose à la main dans `deploy/logos/` (voir
/// `deploy/README.md`), que la box lit avant tout téléchargement.
final backupLogoUris = {
  for (final MapEntry(key: espnId, value: file) in const {
    '25899': 'erh80w1678806719', // Bristol Bears
    '25912': 'z0fq591714808782', // Aviron Bayonnais
    '25920': '9jsg3o1573137449', // USA Perpignan
    '27': '4a7uix1738929941', // Portugal
    '289211': 'cirq4z1773827644', // Espagne
    '289243': 'xejg471716592211', // Chili
    '289268': '9zynsz1719407896', // Hong Kong
    '289356': 'gycle21789949048', // Zimbabwe
    '289361': 'ig54lp1773781322', // Pologne
    '289460': 'm0zs931716752391', // Black Lion
    '289489': 'hltcip1773657320', // Tunisie
    '289766': '6wog8v1694604440', // US Montauban
  }.entries)
    espnId: Uri.https(
      'r2.thesportsdb.com',
      '/images/media/team/badge/$file.png',
    ),
};

/// Vrai si [bytes] commence par la signature d'un PNG. Une page d'erreur
/// servie avec un statut 200 ne sera ni gardée ni affichée.
bool isPng(Uint8List bytes) {
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (bytes.length < signature.length) return false;
  for (var i = 0; i < signature.length; i++) {
    if (bytes[i] != signature[i]) return false;
  }
  return true;
}

/// Où les écussons sont gardés, par id d'équipe.
abstract interface class LogoFiles {
  /// L'écusson gardé, ou `null` s'il n'y en a pas.
  Future<Uint8List?> read(String teamId);

  Future<void> write(String teamId, Uint8List bytes);
}

/// En mémoire : web et tests. Rien ne survit à un redémarrage.
class MemoryLogoFiles implements LogoFiles {
  final _bytes = <String, Uint8List>{};

  @override
  Future<Uint8List?> read(String teamId) async => _bytes[teamId];

  @override
  Future<void> write(String teamId, Uint8List bytes) async =>
      _bytes[teamId] = bytes;
}

/// Va chercher les écussons : sur la carte d'abord, sinon chez ESPN (et
/// les garde alors sur la carte, pour les démarrages sans réseau).
///
/// Ne lève jamais : sans écusson, l'app garde la pastille du club.
class TeamLogos {
  TeamLogos({
    required this.client,
    required this.files,
    this.timeout = const Duration(seconds: 10),
  });

  final http.Client client;
  final LogoFiles files;
  final Duration timeout;

  /// L'id devient un nom de fichier : des chiffres seulement, pour ne
  /// jamais sortir du dossier (`../reglages`).
  static final _validId = RegExp(r'^\d+$');

  Future<Uint8List?> logo(String teamId) async {
    if (!_validId.hasMatch(teamId)) return null;

    try {
      final stored = await files.read(teamId);
      if (stored != null) return stored;
    } on Exception catch (error) {
      _log.warning('Écusson $teamId illisible sur la carte', error);
    }

    // ESPN d'abord ; son 404 (Bayonne, Perpignan…) envoie au secours.
    final backup = backupLogoUris[teamId];
    final bytes =
        await _download(espnLogoUri(teamId)) ??
        (backup == null ? null : await _download(backup));
    if (bytes == null) return null;

    try {
      await files.write(teamId, bytes);
    } on Exception catch (error) {
      _log.warning('Écusson $teamId non gardé sur la carte', error);
    }
    return bytes;
  }

  /// Le PNG à [uri], ou `null` : absent, pas un PNG, pas de réseau ou
  /// trop lent (on réessaiera).
  Future<Uint8List?> _download(Uri uri) async {
    try {
      final response = await client.get(uri).timeout(timeout);
      if (response.statusCode != 200) return null;
      final bytes = response.bodyBytes;
      return isPng(bytes) ? bytes : null;
    } on Exception {
      return null;
    }
  }
}

/// Pas d'écussons par défaut (tests) : `bootstrap()` fournit le vrai.
final teamLogosProvider = Provider<TeamLogos?>((ref) => null);

/// Délai avant de redemander un écusson introuvable : réseau pas encore là
/// au démarrage, ou club sans écusson chez ESPN (trois appels légers).
final logoRetryProvider = Provider<Duration>(
  (ref) => const Duration(minutes: 10),
);

/// L'écusson d'une équipe, ou `null` (la pastille reste affichée).
final teamLogoProvider = FutureProvider.family<Uint8List?, String>((
  ref,
  teamId,
) async {
  final logos = ref.watch(teamLogosProvider);
  if (logos == null) return null;
  final bytes = await logos.logo(teamId);
  // Jeté ou relancé pendant l'attente : `onDispose` ne viendrait plus, le
  // minuteur appellerait un provider mort.
  if (!ref.mounted) return bytes;
  if (bytes == null) {
    final retry = Timer(ref.read(logoRetryProvider), ref.invalidateSelf);
    ref.onDispose(retry.cancel);
  }
  return bytes;
});
