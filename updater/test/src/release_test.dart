import 'package:rugbybox_updater/src/release.dart';
import 'package:test/test.dart';

/// Extrait d'une vraie réponse de `releases/latest` (champs utiles).
Map<String, Object?> _release({
  String tag = 'v2026.12.11',
  List<Map<String, Object?>>? assets,
}) => {
  'tag_name': tag,
  'draft': false,
  'prerelease': false,
  'assets':
      assets ??
      [
        {
          'name': 'rugbybox-arm64.tar.gz',
          'browser_download_url':
              'https://github.com/Mat8313/RugbyBox/releases/download/$tag/rugbybox-arm64.tar.gz',
        },
        {
          'name': 'rugbybox-arm64.tar.gz.sha256',
          'browser_download_url':
              'https://github.com/Mat8313/RugbyBox/releases/download/$tag/rugbybox-arm64.tar.gz.sha256',
        },
      ],
};

void main() {
  group('parseRelease', () {
    test('lit le tag, l’archive et son empreinte', () {
      final release = parseRelease(_release())!;

      expect(release.tag, 'v2026.12.11');
      expect(release.archiveUrl.path, endsWith('/rugbybox-arm64.tar.gz'));
      expect(release.checksumUrl.path, endsWith('.tar.gz.sha256'));
    });

    test('rend null sans archive ou sans empreinte', () {
      expect(parseRelease(_release(assets: [])), isNull);
      expect(
        parseRelease(
          _release(
            assets: [
              {
                'name': 'rugbybox-arm64.tar.gz',
                'browser_download_url': 'https://x/a.tar.gz',
              },
            ],
          ),
        ),
        isNull,
      );
    });

    test('rend null pour une réponse abîmée', () {
      expect(parseRelease(null), isNull);
      expect(parseRelease('texte'), isNull);
      expect(parseRelease({'tag_name': 3, 'assets': <Object>[]}), isNull);
      expect(parseRelease({'tag_name': '', 'assets': <Object>[]}), isNull);
      expect(parseRelease({'tag_name': 'v1', 'assets': 'x'}), isNull);
      expect(
        parseRelease(
          _release(
            assets: [
              {'name': 'rugbybox-arm64.tar.gz', 'browser_download_url': 3},
              {
                'name': 'rugbybox-arm64.tar.gz.sha256',
                'browser_download_url': 'https://x/a.sha256',
              },
            ],
          ),
        ),
        isNull,
      );
    });

    test('refuse un tag qui ferait sortir du dossier des versions', () {
      for (final tag in ['../etc', 'a/b', r'a\b', '.', '..', 'current']) {
        expect(parseRelease(_release(tag: tag)), isNull, reason: tag);
      }
    });
  });

  group('parseChecksum', () {
    const hex =
        '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08';

    test('lit le format de sha256sum', () {
      expect(parseChecksum('$hex  rugbybox-arm64.tar.gz\n'), hex);
      expect(parseChecksum(hex.toUpperCase()), hex);
      expect(parseChecksum('\n  $hex  rugbybox-arm64.tar.gz'), hex);
    });

    test('rend null pour autre chose qu’une empreinte SHA-256', () {
      expect(parseChecksum(''), isNull);
      expect(parseChecksum('abc  fichier'), isNull);
      expect(parseChecksum('${hex}0  f'), isNull);
      expect(parseChecksum('${hex.substring(1)}g  f'), isNull);
    });
  });
}
