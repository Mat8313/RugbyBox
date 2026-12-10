import 'dart:io';

import 'package:rugbybox_updater/src/github_releases.dart';
import 'package:rugbybox_updater/src/release.dart';
import 'package:rugbybox_updater/src/release_store.dart';
import 'package:rugbybox_updater/src/updater.dart';
import 'package:test/test.dart';

/// GitHub simulé : une dernière release, et une archive qu'on « télécharge »
/// en écrivant le tag dedans.
class _FakeGitHub implements ReleaseSource {
  Object? latestError;
  Object? downloadError;
  String? tag = 'v2';
  int downloads = 0;

  @override
  Future<Release?> latest() async {
    if (latestError case final error?) throw error;
    final tag = this.tag;
    if (tag == null) return null;
    return Release(
      tag: tag,
      archiveUrl: Uri.parse('https://x/$tag.tar.gz'),
      checksumUrl: Uri.parse('https://x/$tag.sha256'),
    );
  }

  @override
  Future<void> download(Release release, File file) async {
    downloads++;
    if (downloadError case final error?) throw error;
    file.writeAsStringSync(release.tag);
  }
}

/// « Extrait » l'archive : un run.sh qui contient le tag, sauf si [withRunSh]
/// est faux (archive mal construite).
class _FakeExtractor implements Extractor {
  bool withRunSh = true;

  @override
  Future<void> extract(File archive, Directory into) async {
    // Un fichier de plus, comme le reste du bundle : un dossier jamais vide.
    File('${into.path}/app.so').writeAsStringSync('bundle');
    if (withRunSh) {
      File('${into.path}/run.sh').writeAsStringSync(archive.readAsStringSync());
    }
  }
}

/// Le service et son signal de vie : [alive] dit si la version lancée
/// répond. Note les versions redémarrées.
class _FakeApp implements AppControl, Heartbeat {
  _FakeApp(this.store);

  final ReleaseStore store;
  final List<String?> restarts = [];
  bool Function(String? tag) alive = (_) => true;
  bool cleared = false;

  @override
  Future<void> restart() async => restarts.add(store.currentTag());

  @override
  Future<void> clear() async => cleared = true;

  @override
  Future<bool> waitForSignal() async => alive(store.currentTag());
}

void main() {
  late Directory root;
  late ReleaseStore store;
  late _FakeGitHub github;
  late _FakeExtractor extractor;
  late _FakeApp app;
  late BadTags badTags;
  late List<String> logs;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('rugbybox_updater');
    addTearDown(() => root.deleteSync(recursive: true));
    store = ReleaseStore(Directory('${root.path}/opt'));
    Directory('${root.path}/opt/releases/v1').createSync(recursive: true);
    File('${root.path}/opt/releases/v1/run.sh').writeAsStringSync('v1');
    await store.switchTo('v1');
    github = _FakeGitHub();
    extractor = _FakeExtractor();
    app = _FakeApp(store);
    badTags = BadTags(File('${root.path}/state/mauvaises_versions.txt'));
    logs = [];
  });

  Updater updater({bool force = false}) => Updater(
    source: github,
    store: store,
    extractor: extractor,
    app: app,
    heartbeat: app,
    badTags: badTags,
    log: logs.add,
    force: force,
  );

  group('version posée à la main (deploy.ps1)', () {
    const manual = '20261210-221500-ab522ad';

    setUp(() async {
      Directory('${root.path}/opt/releases/$manual').createSync();
      File('${root.path}/opt/releases/$manual/run.sh').writeAsStringSync('dev');
      await store.switchTo(manual);
    });

    test('n’y touche pas, sans même interroger GitHub', () async {
      github.latestError = StateError('GitHub ne devait pas être appelé');

      expect(await updater().run(), UpdateOutcome.skippedManual);
      expect(store.currentTag(), manual);
      expect(app.restarts, isEmpty);
      expect(logs, [
        'Version $manual posée à la main : pas de mise à jour '
            '(rugbybox-updater --force pour reprendre)',
      ]);
    });

    test('sans rien préciser, la version manuelle est protégée', () async {
      final outcome = await Updater(
        source: github,
        store: store,
        extractor: extractor,
        app: app,
        heartbeat: app,
        badTags: badTags,
        log: logs.add,
      ).run();

      expect(outcome, UpdateOutcome.skippedManual);
    });

    test('--force installe la dernière release et garde la manuelle', () async {
      expect(await updater(force: true).run(), UpdateOutcome.installed);

      expect(store.currentTag(), 'v2');
      expect(store.has(manual), isTrue);
    });

    test('une release se reconnaît à son v', () {
      expect(isReleaseTag('v2026.12.11'), isTrue);
      expect(isReleaseTag(manual), isFalse);
      expect(isReleaseTag('V2'), isFalse);
    });
  });

  test('déjà à jour : ne télécharge rien', () async {
    github.tag = 'v1';

    expect(await updater().run(), UpdateOutcome.upToDate);
    expect(github.downloads, 0);
    expect(app.restarts, isEmpty);
  });

  test('installe la nouvelle version, la lance, garde l’ancienne', () async {
    expect(await updater().run(), UpdateOutcome.installed);

    expect(store.currentTag(), 'v2');
    expect(File('${root.path}/opt/current/run.sh').readAsStringSync(), 'v2');
    expect(app.cleared, isTrue);
    expect(app.restarts, ['v2']);
    expect(store.has('v1'), isTrue);
    expect(logs.last, contains('v2'));
  });

  test('ne garde que la nouvelle et la précédente', () async {
    Directory('${root.path}/opt/releases/v0').createSync();

    await updater().run();

    expect(store.has('v0'), isFalse);
    expect(store.has('v1'), isTrue);
    expect(store.has('v2'), isTrue);
    expect(
      File('${root.path}/opt/rugbybox-arm64.tar.gz').existsSync(),
      isFalse,
    );
  });

  test(
    'sans signal de vie : revient à l’ancienne et note la mauvaise',
    () async {
      app.alive = (tag) => tag != 'v2';

      expect(await updater().run(), UpdateOutcome.rolledBack);

      expect(store.currentTag(), 'v1');
      expect(app.restarts, ['v2', 'v1']);
      expect(badTags.read(), {'v2'});
      expect(logs.last, contains('v2'));
    },
  );

  test('une mauvaise version n’est jamais retentée', () async {
    badTags.add('v2');

    expect(await updater().run(), UpdateOutcome.skippedBad);
    expect(github.downloads, 0);
    expect(store.currentTag(), 'v1');
  });

  test('première installation sans signal : gardée, mais notée', () async {
    final fresh = ReleaseStore(Directory('${root.path}/neuf'));
    app = _FakeApp(fresh)..alive = (_) => false;

    final outcome = await Updater(
      source: github,
      store: fresh,
      extractor: extractor,
      app: app,
      heartbeat: app,
      badTags: badTags,
      log: logs.add,
    ).run();

    expect(outcome, UpdateOutcome.installedWithoutSignal);
    expect(fresh.currentTag(), 'v2');
    expect(badTags.read(), {'v2'});
  });

  test('repart d’un dossier de préparation propre après une coupure', () async {
    final staging = store.stagingDir('v2')..createSync(recursive: true);
    File('${staging.path}/vieux').writeAsStringSync('reste');

    expect(await updater().run(), UpdateOutcome.installed);

    expect(File('${root.path}/opt/releases/v2/vieux').existsSync(), isFalse);
  });

  group('journal (journalctl -u rugbybox-updater)', () {
    test('installée', () async {
      await updater().run();
      expect(logs, ['Bascule de v1 vers v2', 'Version v2 installée']);
    });

    test('déjà à jour', () async {
      github.tag = 'v1';
      await updater().run();
      expect(logs, ['Déjà à jour (v1)']);
    });

    test('mauvaise version', () async {
      badTags.add('v2');
      await updater().run();
      expect(logs, [
        'Version v2 ignorée : elle n’a pas démarré la dernière fois',
      ]);
    });

    test('retour en arrière', () async {
      app.alive = (tag) => tag != 'v2';
      await updater().run();
      expect(logs, [
        'Bascule de v1 vers v2',
        'Version v2 muette : retour à v1',
      ]);
    });

    test('réponse illisible', () async {
      github.tag = null;
      await updater().run();
      expect(logs, [
        'Dernière version introuvable : '
            'FormatException: réponse de GitHub illisible',
      ]);
    });

    test('archive sans run.sh', () async {
      extractor.withRunSh = false;
      await updater().run();
      expect(logs, [
        'Installation de v2 abandonnée : FormatException: archive sans run.sh',
      ]);
    });

    test('première installation muette', () async {
      final fresh = ReleaseStore(Directory('${root.path}/neuf'));
      app = _FakeApp(fresh)..alive = (_) => false;
      await Updater(
        source: github,
        store: fresh,
        extractor: extractor,
        app: app,
        heartbeat: app,
        badTags: badTags,
        log: logs.add,
      ).run();
      expect(logs, [
        'Bascule de rien vers v2',
        'Version v2 muette, gardée faute de version précédente',
      ]);
    });
  });

  group('échecs avant la bascule : rien ne change', () {
    Future<void> expectUntouched(UpdateOutcome expected) async {
      expect(await updater().run(), expected);
      expect(store.currentTag(), 'v1');
      expect(app.restarts, isEmpty);
      expect(store.has('v2'), isFalse);
      expect(store.stagingDir('v2').existsSync(), isFalse);
      expect(badTags.read(), isEmpty);
    }

    test('GitHub injoignable', () async {
      github.latestError = const SocketException('pas de réseau');
      await expectUntouched(UpdateOutcome.failed);
      expect(logs.last, contains('pas de réseau'));
    });

    test('réponse de GitHub illisible', () async {
      github.tag = null;
      await expectUntouched(UpdateOutcome.failed);
    });

    test('archive refusée (empreinte)', () async {
      github.downloadError = ChecksumException('différente');
      await expectUntouched(UpdateOutcome.failed);
    });

    test('archive sans run.sh', () async {
      extractor.withRunSh = false;
      await expectUntouched(UpdateOutcome.failed);
    });
  });

  group('BadTags', () {
    test('ignore les lignes vides et les espaces', () {
      badTags.file
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('  v2 \n\n   \nv3\n');

      expect(badTags.read(), {'v2', 'v3'});
    });

    test('crée les dossiers manquants', () {
      final nested = BadTags(File('${root.path}/a/b/c/mauvaises.txt'))
        ..add('v2');

      expect(nested.read(), {'v2'});
    });

    test('vide sans fichier, puis se souvient des tags ajoutés', () {
      expect(badTags.read(), isEmpty);

      badTags.add('v2');
      badTags.add('v3');

      expect(BadTags(badTags.file).read(), {'v2', 'v3'});
    });
  });
}
