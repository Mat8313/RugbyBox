import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:rugby_box/core/data/espn/caching_espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_data_source.dart';
import 'package:rugby_box/core/data/espn/espn_dtos.dart';
import 'package:rugby_box/core/data/espn/espn_mapper.dart';
import 'package:rugby_box/core/storage/json_store.dart';

import '../../../support/fixture_data_source.dart';

/// Source qu'on peut couper, et dont on choisit le classement rendu.
class _Source implements EspnDataSource {
  _Source(this.standings);

  EspnStandingsDto standings;
  Exception? failure;
  int scoreboardCalls = 0;

  @override
  Future<EspnScoreboardDto> fetchScoreboard(String leagueId, DateTime day) {
    scoreboardCalls++;
    return Future.value(const EspnScoreboardDto(events: []));
  }

  @override
  Future<EspnStandingsDto> fetchStandings(String leagueId, int season) async {
    if (failure case final failure?) throw failure;
    return standings;
  }
}

/// Store dont l'écriture échoue toujours.
class _ReadOnlyStore extends MemoryJsonStore {
  @override
  Future<void> write(String name, Object? json) async =>
      throw Exception('carte en lecture seule');
}

void main() {
  late EspnStandingsDto top14;
  late _Source source;
  late MemoryJsonStore store;
  late CachingEspnDataSource caching;
  final outage = Exception('réseau coupé');
  const empty = EspnStandingsDto(children: []);

  setUp(() async {
    top14 = EspnStandingsDto.fromJson(
      await readEspnFixture('standings_top14_2027.json'),
    );
    source = _Source(top14);
    store = MemoryJsonStore();
    caching = CachingEspnDataSource(inner: source, store: store);
  });

  group('CachingEspnDataSource', () {
    test('laisse passer le scoreboard sans le garder', () async {
      await caching.fetchScoreboard('270559', DateTime.utc(2026, 12, 12));

      expect(source.scoreboardCalls, 1);
    });

    test('rend le classement frais quand ESPN répond', () async {
      final standings = await caching.fetchStandings('270559', 2027);

      expect(collectEspnTeamIds(standings), hasLength(14));
    });

    test(
      'ressort le dernier classement gardé quand ESPN ne répond plus',
      () async {
        await caching.fetchStandings('270559', 2027);
        source.failure = outage;

        final standings = await caching.fetchStandings('270559', 2027);

        expect(collectEspnTeamIds(standings), collectEspnTeamIds(top14));
      },
    );

    test('le retrouve après un redémarrage (nouvelle instance)', () async {
      await caching.fetchStandings('270559', 2027);
      source.failure = outage;
      final restarted = CachingEspnDataSource(inner: source, store: store);

      final standings = await restarted.fetchStandings('270559', 2027);

      expect(collectEspnTeamIds(standings), hasLength(14));
    });

    test('relance la panne quand rien n’a été gardé', () async {
      source.failure = outage;

      await expectLater(
        caching.fetchStandings('270559', 2027),
        throwsA(same(outage)),
      );
    });

    test('ne mélange ni les saisons ni les ligues', () async {
      await caching.fetchStandings('270559', 2027);
      source.failure = outage;

      await expectLater(
        caching.fetchStandings('270559', 2026),
        throwsA(same(outage)),
      );
      await expectLater(
        caching.fetchStandings('271937', 2027),
        throwsA(same(outage)),
      );
    });

    test(
      'n’écrase pas un bon classement par une réponse sans équipe',
      () async {
        await caching.fetchStandings('270559', 2027);
        source.standings = empty;
        await caching.fetchStandings('270559', 2027);
        source.failure = outage;

        final standings = await caching.fetchStandings('270559', 2027);

        expect(collectEspnTeamIds(standings), hasLength(14));
      },
    );

    test('ressort le classement gardé quand ESPN répond sans équipe', () async {
      // Vu le 19/12 : ESPN répond 200, mais `children[].standings` a
      // disparu. Sans ça, une box redémarrée n'a plus de classement.
      await caching.fetchStandings('270559', 2027);
      source.standings = empty;
      final restarted = CachingEspnDataSource(inner: source, store: store);

      final standings = await restarted.fetchStandings('270559', 2027);

      expect(collectEspnTeamIds(standings), collectEspnTeamIds(top14));
    });

    test(
      'rend quand même la réponse sans équipe : le repository tranche',
      () async {
        source.standings = empty;

        final standings = await caching.fetchStandings('270559', 2027);

        expect(collectEspnTeamIds(standings), isEmpty);
      },
    );

    test('relance la panne si le document gardé est abîmé', () async {
      await store.write(cachedStandingsName('270559', 2027), {
        'children': 'pas une liste',
      });
      source.failure = outage;

      await expectLater(
        caching.fetchStandings('270559', 2027),
        throwsA(same(outage)),
      );
    });

    test(
      'rend le classement frais même si la carte refuse l’écriture',
      () async {
        final readOnly = CachingEspnDataSource(
          inner: source,
          store: _ReadOnlyStore(),
        );

        final standings = await readOnly.fetchStandings('270559', 2027);

        expect(collectEspnTeamIds(standings), hasLength(14));
      },
    );
  });

  group('CachingEspnDataSource, journal', () {
    late List<LogRecord> records;

    setUp(() {
      records = [];
      final subscription = Logger.root.onRecord.listen(records.add);
      addTearDown(subscription.cancel);
    });

    test('note, en info, un classement relu sur la carte', () async {
      await caching.fetchStandings('270559', 2027);
      source.failure = outage;

      await caching.fetchStandings('270559', 2027);

      expect(records.single.level, Level.INFO);
      expect(records.single.loggerName, 'CachingEspnDataSource');
      expect(records.single.message, contains('2027'));
    });

    test('note, en info, un classement vide remplacé par la carte', () async {
      await caching.fetchStandings('270559', 2027);
      source.standings = empty;

      await caching.fetchStandings('270559', 2027);

      expect(records.single.level, Level.INFO);
      expect(records.single.message, contains('vide'));
      expect(records.single.message, contains('2027'));
    });

    test('note, en warning, une écriture refusée, avec l’erreur', () async {
      final readOnly = CachingEspnDataSource(
        inner: source,
        store: _ReadOnlyStore(),
      );

      await readOnly.fetchStandings('270559', 2027);

      expect(records.single.level, Level.WARNING);
      expect(records.single.message, isNotEmpty);
      expect(records.single.error, isA<Exception>());
    });

    test('ne note rien quand tout va bien', () async {
      await caching.fetchStandings('270559', 2027);

      expect(records, isEmpty);
    });
  });
}
