import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logging/logging.dart';
import 'package:rugby_box/core/logos/team_logos.dart';

/// Les 8 octets de signature d'un PNG, suivis de quoi faire une image.
final _png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, //
]);

/// Fichiers qui comptent les écritures, et peuvent tomber en panne.
class _Files extends MemoryLogoFiles {
  int reads = 0;
  int writes = 0;
  bool brokenRead = false;
  bool brokenWrite = false;

  @override
  Future<Uint8List?> read(String teamId) async {
    reads++;
    if (brokenRead) throw Exception('carte illisible');
    return super.read(teamId);
  }

  @override
  Future<void> write(String teamId, Uint8List bytes) async {
    if (brokenWrite) throw Exception('carte en lecture seule');
    writes++;
    await super.write(teamId, bytes);
  }
}

void main() {
  late _Files files;
  late List<Uri> requests;

  setUp(() {
    files = _Files();
    requests = [];
  });

  TeamLogos logosAnswering(http.Response Function() answer) => TeamLogos(
    client: MockClient((request) async {
      requests.add(request.url);
      return answer();
    }),
    files: files,
  );

  test('l’adresse de l’écusson ESPN d’une équipe', () {
    expect(
      espnLogoUri('25986').toString(),
      'https://a.espncdn.com/i/teamlogos/rugby/teams/500/25986.png',
    );
  });

  group('isPng', () {
    test('reconnaît la signature d’un PNG', () {
      expect(isPng(_png), isTrue);
      // La signature seule suffit : la borne est la longueur exacte.
      expect(isPng(Uint8List.sublistView(_png, 0, 8)), isTrue);
    });

    test('refuse le reste : page d’erreur, fichier tronqué, octet changé', () {
      expect(isPng(Uint8List.fromList('<html>'.codeUnits)), isFalse);
      expect(isPng(Uint8List.sublistView(_png, 0, 7)), isFalse);
      for (var i = 0; i < 8; i++) {
        final changed = Uint8List.fromList(_png)..[i] ^= 0xFF;
        expect(isPng(changed), isFalse, reason: 'octet $i');
      }
    });
  });

  group('TeamLogos.logo', () {
    test('télécharge l’écusson, le garde sur la carte et le rend', () async {
      final logos = logosAnswering(() => http.Response.bytes(_png, 200));

      expect(await logos.logo('25986'), _png);
      expect(requests, [espnLogoUri('25986')]);
      expect(await files.read('25986'), _png);
    });

    test('déjà sur la carte : aucun appel réseau', () async {
      await files.write('25986', _png);
      final logos = logosAnswering(() => fail('pas de réseau attendu'));

      expect(await logos.logo('25986'), _png);
      expect(requests, isEmpty);
    });

    test('pas d’écusson chez ESPN (404) : rien', () async {
      final logos = logosAnswering(() => http.Response('absent', 404));

      expect(await logos.logo('25912'), isNull);
      expect(files.writes, 0);
    });

    test('un statut d’erreur ne compte pas, même avec une image', () async {
      final logos = logosAnswering(() => http.Response.bytes(_png, 500));

      expect(await logos.logo('25986'), isNull);
      expect(files.writes, 0);
    });

    test('abandonne au bout de 10 s par défaut', () {
      expect(
        TeamLogos(
          client: MockClient((_) async => http.Response('', 404)),
          files: files,
        ).timeout,
        const Duration(seconds: 10),
      );
    });

    test(
      'note dans le journal une carte illisible ou en lecture seule',
      () async {
        final messages = <String>[];
        final subscription = Logger.root.onRecord.listen(
          (record) => messages.add('${record.level.name} ${record.message}'),
        );
        addTearDown(subscription.cancel);
        files
          ..brokenRead = true
          ..brokenWrite = true;
        final logos = logosAnswering(() => http.Response.bytes(_png, 200));

        await logos.logo('25986');

        expect(messages, [
          'WARNING Écusson 25986 illisible sur la carte',
          'WARNING Écusson 25986 non gardé sur la carte',
        ]);
      },
    );

    test('autre chose qu’un PNG : rien, et rien de gardé', () async {
      final logos = logosAnswering(() => http.Response('<html>', 200));

      expect(await logos.logo('25986'), isNull);
      expect(files.writes, 0);
    });

    test('pas de réseau : rien, sans lever', () async {
      final logos = TeamLogos(
        client: MockClient((_) => throw http.ClientException('DNS')),
        files: files,
      );

      expect(await logos.logo('25986'), isNull);
    });

    test('réseau qui ne répond pas : abandonne au bout du délai', () async {
      final logos = TeamLogos(
        client: MockClient((_) => Completer<http.Response>().future),
        files: files,
        timeout: const Duration(milliseconds: 10),
      );

      expect(await logos.logo('25986'), isNull);
    });

    test('carte illisible : télécharge quand même', () async {
      files.brokenRead = true;
      final logos = logosAnswering(() => http.Response.bytes(_png, 200));

      expect(await logos.logo('25986'), _png);
    });

    test('carte en lecture seule : l’écusson s’affiche quand même', () async {
      files.brokenWrite = true;
      final logos = logosAnswering(() => http.Response.bytes(_png, 200));

      expect(await logos.logo('25986'), _png);
    });

    test('un id qui n’est pas un nombre ne sort jamais du dossier', () async {
      final logos = logosAnswering(() => http.Response.bytes(_png, 200));

      for (final id in ['', '../reglages', '25986/..', 'abc']) {
        expect(await logos.logo(id), isNull, reason: id);
      }
      expect(requests, isEmpty);
    });
  });

  group('TeamLogos.logo, source de secours', () {
    // Bayonne : pas d'écusson chez ESPN, mais chez TheSportsDB.
    const bayonne = '25912';

    test('les 12 équipes qu’ESPN n’a pas (relevé du 11/12)', () {
      expect(
        backupLogoUris.keys,
        unorderedEquals([
          '25899', '25912', '25920', '27', '289211', '289243', //
          '289268', '289356', '289361', '289460', '289489', '289766',
        ]),
      );
      // Chaque fichier a été vérifié à la main (200, PNG) le 11/12.
      const files = {
        '25899': 'erh80w1678806719',
        '25912': 'z0fq591714808782',
        '25920': '9jsg3o1573137449',
        '27': '4a7uix1738929941',
        '289211': 'cirq4z1773827644',
        '289243': 'xejg471716592211',
        '289268': '9zynsz1719407896',
        '289356': 'gycle21789949048',
        '289361': 'ig54lp1773781322',
        '289460': 'm0zs931716752391',
        '289489': 'hltcip1773657320',
        '289766': '6wog8v1694604440',
      };
      for (final MapEntry(key: id, value: file) in files.entries) {
        expect(
          backupLogoUris[id].toString(),
          'https://r2.thesportsdb.com/images/media/team/badge/$file.png',
          reason: id,
        );
      }
    });

    test('ESPN n’a rien : prend le secours, et le garde', () async {
      final backup = backupLogoUris[bayonne]!;
      final withBackup = TeamLogos(
        client: MockClient((request) async {
          requests.add(request.url);
          return request.url == backup
              ? http.Response.bytes(_png, 200)
              : http.Response('', 404);
        }),
        files: files,
      );

      expect(await withBackup.logo(bayonne), _png);
      expect(requests, [espnLogoUri(bayonne), backup]);
      expect(await files.read(bayonne), _png);
    });

    test('le secours en panne aussi : rien', () async {
      final logos = logosAnswering(() => http.Response('', 404));

      expect(await logos.logo(bayonne), isNull);
      expect(requests, hasLength(2));
    });

    test('ESPN répond : le secours n’est pas appelé', () async {
      final logos = logosAnswering(() => http.Response.bytes(_png, 200));

      expect(await logos.logo(bayonne), _png);
      expect(requests, [espnLogoUri(bayonne)]);
    });
  });

  group('teamLogoProvider', () {
    test('rien sans TeamLogos (tests, mode sans écussons)', () async {
      final container = ProviderContainer.test();
      expect(await container.read(teamLogoProvider('25986').future), isNull);
    });

    test('rend l’écusson', () async {
      await files.write('25986', _png);
      final container = ProviderContainer.test(
        overrides: [
          teamLogosProvider.overrideWithValue(
            logosAnswering(() => http.Response('', 500)),
          ),
        ],
      );

      expect(await container.read(teamLogoProvider('25986').future), _png);
    });

    test('réessaie plus tard quand il n’y avait rien', () async {
      var available = false;
      final container = ProviderContainer.test(
        overrides: [
          teamLogosProvider.overrideWithValue(
            logosAnswering(
              () => available
                  ? http.Response.bytes(_png, 200)
                  : http.Response('', 503),
            ),
          ),
          logoRetryProvider.overrideWithValue(const Duration(milliseconds: 20)),
        ],
      );
      container.listen(teamLogoProvider('25986'), (_, _) {});
      expect(await container.read(teamLogoProvider('25986').future), isNull);

      available = true;
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(container.read(teamLogoProvider('25986')).value, _png);
    });

    test('ne redemande rien quand l’écusson est là', () async {
      final container = ProviderContainer.test(
        overrides: [
          teamLogosProvider.overrideWithValue(
            logosAnswering(() => http.Response.bytes(_png, 200)),
          ),
          logoRetryProvider.overrideWithValue(const Duration(milliseconds: 20)),
        ],
      );
      container.listen(teamLogoProvider('25986'), (_, _) {});
      expect(await container.read(teamLogoProvider('25986').future), _png);
      final writes = files.writes;

      await Future<void>.delayed(const Duration(milliseconds: 80));

      // Un réessai relirait la carte : aucune nouvelle lecture ni écriture.
      expect(files.writes, writes);
      expect(requests, hasLength(1));
      expect(files.reads, 1);
    });

    test('réessai toutes les 10 minutes', () {
      expect(
        ProviderContainer.test().read(logoRetryProvider),
        const Duration(minutes: 10),
      );
    });
  });
}
