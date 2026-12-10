import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'release.dart';
import 'updater.dart';

/// GitHub a répondu autre chose que 200 (limite d'appels, release absente).
class GitHubException implements Exception {
  GitHubException(this.statusCode, this.url);

  final int statusCode;
  final Uri url;

  @override
  String toString() => 'GitHub a répondu $statusCode pour $url';
}

/// L'archive téléchargée n'a pas l'empreinte annoncée : abîmée en route, ou
/// pas celle qu'on croit. On ne l'installe pas.
class ChecksumException implements Exception {
  ChecksumException(this.message);

  final String message;

  @override
  String toString() => 'Empreinte refusée : $message';
}

/// Les releases d'un dépôt public : sans jeton, 60 appels par heure, bien
/// assez pour un appel par nuit.
class GitHubReleases implements ReleaseSource {
  GitHubReleases(this._client, {required this.repository});

  final http.Client _client;

  /// `propriétaire/dépôt`.
  final String repository;

  static const _headers = {
    // GitHub refuse les requêtes sans User-Agent.
    'User-Agent': 'rugbybox-updater',
    'Accept': 'application/vnd.github+json',
  };

  /// La dernière release publiée, ou `null` si la réponse est illisible.
  @override
  Future<Release?> latest() async {
    final url = Uri.https(
      'api.github.com',
      '/repos/$repository/releases/latest',
    );
    final response = await _client.get(url, headers: _headers);
    if (response.statusCode != 200) {
      throw GitHubException(response.statusCode, url);
    }
    try {
      return parseRelease(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException {
      return null;
    }
  }

  /// Télécharge l'archive de [release] dans [file] et vérifie son empreinte
  /// SHA-256. En cas d'échec, [file] est effacé : jamais d'archive douteuse
  /// sur la carte.
  @override
  Future<void> download(Release release, File file) async {
    try {
      final expected = parseChecksum(await _readText(release.checksumUrl));
      if (expected == null) {
        throw ChecksumException('fichier d’empreinte illisible');
      }

      final response = await _client.send(
        http.Request('GET', release.archiveUrl)..headers.addAll(_headers),
      );
      if (response.statusCode != 200) {
        throw GitHubException(response.statusCode, release.archiveUrl);
      }
      // L'empreinte se calcule pendant l'écriture : un seul passage sur
      // les octets, rien de gros en mémoire.
      final sink = file.openWrite();
      final digest = await sha256
          .bind(
            response.stream.map((chunk) {
              sink.add(chunk);
              return chunk;
            }),
          )
          .first;
      await sink.flush();
      await sink.close();

      if (digest.toString() != expected) {
        throw ChecksumException('attendue $expected, reçue $digest');
      }
    } on Exception {
      if (file.existsSync()) file.deleteSync();
      rethrow;
    }
  }

  Future<String> _readText(Uri url) async {
    final response = await _client.get(url, headers: _headers);
    if (response.statusCode != 200) {
      throw GitHubException(response.statusCode, url);
    }
    return utf8.decode(response.bodyBytes);
  }
}
