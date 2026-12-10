import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rugbybox_updater/src/github_releases.dart';
import 'package:rugbybox_updater/src/release.dart';
import 'package:test/test.dart';

void main() {
  final archive = utf8.encode('contenu de l’archive');
  final digest = sha256.convert(archive).toString();
  final release = Release(
    tag: 'v2',
    archiveUrl: Uri.parse('https://example.test/a.tar.gz'),
    checksumUrl: Uri.parse('https://example.test/a.tar.gz.sha256'),
  );

  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('rugbybox_gh');
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  group('GitHubReleases.latest', () {
    test('interroge releases/latest du dépôt, en se présentant', () async {
      late http.Request seen;
      final github = GitHubReleases(
        MockClient((request) async {
          seen = request;
          return http.Response(
            jsonEncode({
              'tag_name': 'v2',
              'assets': [
                {'name': archiveName, 'browser_download_url': 'https://x/a'},
                {'name': checksumName, 'browser_download_url': 'https://x/b'},
              ],
            }),
            200,
          );
        }),
        repository: 'Mat8313/RugbyBox',
      );

      final latest = await github.latest();

      expect(latest?.tag, 'v2');
      expect(
        seen.url.toString(),
        'https://api.github.com/repos/Mat8313/RugbyBox/releases/latest',
      );
      expect(seen.headers['User-Agent'], 'rugbybox-updater');
      expect(seen.headers['Accept'], 'application/vnd.github+json');
    });

    test('lève une GitHubException sur un statut autre que 200', () async {
      final github = GitHubReleases(
        MockClient((_) async => http.Response('limite atteinte', 403)),
        repository: 'a/b',
      );

      await expectLater(
        github.latest(),
        throwsA(
          isA<GitHubException>().having(
            (e) => e.toString(),
            'message',
            contains('403'),
          ),
        ),
      );
    });

    test('rend null pour une réponse illisible', () async {
      final github = GitHubReleases(
        MockClient((_) async => http.Response('pas du json', 200)),
        repository: 'a/b',
      );

      expect(await github.latest(), isNull);
    });
  });

  group('GitHubReleases.download', () {
    var archiveRequests = 0;
    setUp(() => archiveRequests = 0);

    GitHubReleases serving({
      String? checksum,
      int archiveStatus = 200,
      int checksumStatus = 200,
    }) => GitHubReleases(
      MockClient.streaming((request, _) async {
        if (request.url == release.checksumUrl) {
          return http.StreamedResponse(
            Stream.value(utf8.encode('${checksum ?? digest}  a.tar.gz\n')),
            checksumStatus,
          );
        }
        archiveRequests++;
        return http.StreamedResponse(
          Stream.fromIterable([archive.sublist(0, 5), archive.sublist(5)]),
          archiveStatus,
        );
      }),
      repository: 'a/b',
    );

    test('écrit l’archive quand son empreinte est la bonne', () async {
      final file = File('${dir.path}/a.tar.gz');

      await serving().download(release, file);

      expect(file.readAsBytesSync(), archive);
    });

    test('refuse une archive à l’empreinte différente, et l’efface', () async {
      final file = File('${dir.path}/a.tar.gz');

      await expectLater(
        serving(checksum: 'a' * 64).download(release, file),
        throwsA(isA<ChecksumException>()),
      );
      expect(file.existsSync(), isFalse);
    });

    test('refuse un fichier d’empreinte illisible, sans télécharger', () async {
      await expectLater(
        serving(checksum: 'nimporte').download(release, File('${dir.path}/a')),
        throwsA(
          isA<ChecksumException>().having(
            (e) => e.toString(),
            'message',
            'Empreinte refusée : fichier d’empreinte illisible',
          ),
        ),
      );
      expect(archiveRequests, 0);
    });

    test('lève une GitHubException si l’empreinte ne vient pas', () async {
      await expectLater(
        serving(checksumStatus: 404).download(release, File('${dir.path}/a')),
        throwsA(isA<GitHubException>()),
      );
      expect(archiveRequests, 0);
    });

    test('le refus dit quelle empreinte était attendue et reçue', () async {
      await expectLater(
        serving(checksum: 'a' * 64).download(release, File('${dir.path}/a')),
        throwsA(
          isA<ChecksumException>().having(
            (e) => e.message,
            'message',
            'attendue ${'a' * 64}, reçue $digest',
          ),
        ),
      );
    });

    test('lève une GitHubException si l’archive ne vient pas', () async {
      final file = File('${dir.path}/a.tar.gz');

      await expectLater(
        serving(archiveStatus: 404).download(release, file),
        throwsA(isA<GitHubException>()),
      );
      expect(file.existsSync(), isFalse);
    });
  });
}
