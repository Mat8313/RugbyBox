import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/screen_power.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/core/time/clock_sync.dart';
import 'package:rugby_box/features/fixtures/presentation/matches_notifier.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';
import 'package:rugby_box/features/settings/presentation/settings_notifier.dart';

/// « Un match en direct ? », basculé à la main.
final _live = NotifierProvider<_Live, bool>(_Live.new);

class _Live extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

class _FixedMatches extends MatchesNotifier {
  _FixedMatches(this._matches);

  final List<Match> _matches;

  @override
  Future<List<Match>> build() async => _matches;
}

Match _match(MatchStatus status) => Match(
  id: '1',
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 12, 11, 20),
  status: status,
  homeTeam: const Team(id: '1', name: 'A', shortName: 'A'),
  awayTeam: const Team(id: '2', name: 'B', shortName: 'B'),
);

void main() {
  // 3 h à Paris en décembre (UTC + 1) : en pleine nuit.
  final night = DateTime.utc(2026, 12, 11, 2);
  final day = DateTime.utc(2026, 12, 11, 11);

  test('toujours allumé quand désactivé (tests, web)', () {
    final container = ProviderContainer.test(
      overrides: [clockProvider.overrideWithValue(() => night)],
    );

    expect(container.read(screenOnProvider), isTrue);
  });

  test('vérifie l’heure toutes les 30 s', () {
    expect(
      ProviderContainer.test().read(screenTickProvider),
      const Duration(seconds: 30),
    );
  });

  group('liveMatchProvider', () {
    Future<bool> liveWith(List<Match> matches) async {
      final container = ProviderContainer.test(
        overrides: [matchesProvider.overrideWith(() => _FixedMatches(matches))],
      );
      container.listen(liveMatchProvider, (_, _) {});
      await container.read(matchesProvider.future);
      return container.read(liveMatchProvider);
    }

    test('vrai seulement si un match est en cours', () async {
      expect(await liveWith([_match(MatchStatus.inProgress)]), isTrue);
      expect(await liveWith([_match(MatchStatus.planned)]), isFalse);
      expect(await liveWith([]), isFalse);
    });

    test('faux tant que les matchs chargent', () {
      final container = ProviderContainer.test();
      expect(container.read(liveMatchProvider), isFalse);
    });
  });

  group('ScreenOnNotifier activé', () {
    late DateTime now;
    late bool synced;
    late ProviderContainer container;

    setUp(() {
      now = night;
      synced = true;
      container = ProviderContainer.test(
        overrides: [
          screenOnProvider.overrideWith(() => ScreenOnNotifier(enabled: true)),
          clockProvider.overrideWithValue(() => now),
          clockSyncCheckProvider.overrideWithValue(() => synced),
          liveMatchProvider.overrideWith((ref) => ref.watch(_live)),
          screenTickProvider.overrideWithValue(
            const Duration(milliseconds: 20),
          ),
        ],
      );
      container.listen(screenOnProvider, (_, _) {});
    });

    bool on() => container.read(screenOnProvider);
    Future<void> tick() =>
        Future<void>.delayed(const Duration(milliseconds: 50));

    test('éteint la nuit, rallumé au matin au tic suivant', () async {
      expect(on(), isFalse);

      now = day;
      await tick();

      expect(on(), isTrue);
    });

    test('un appui rallume, puis ça se rééteint', () async {
      container.read(screenOnProvider.notifier).wake();
      expect(on(), isTrue);

      now = now.add(const Duration(minutes: 3));
      await tick();

      expect(on(), isFalse);
    });

    test('un match en direct rallume tout de suite', () async {
      container.read(_live.notifier).set(true);
      await Future<void>.delayed(Duration.zero);

      expect(on(), isTrue);
    });

    test('horloge pas réglée : allumé au tic suivant', () async {
      synced = false;
      await tick();

      expect(on(), isTrue);
    });
  });

  test(
    'allumé pendant le parcours du premier démarrage, même la nuit',
    () async {
      final container = ProviderContainer.test(
        overrides: [
          screenOnProvider.overrideWith(() => ScreenOnNotifier(enabled: true)),
          clockProvider.overrideWithValue(() => night),
          clockSyncCheckProvider.overrideWithValue(() => true),
          initialSettingsProvider.overrideWithValue(
            const Settings(setupDone: false),
          ),
        ],
      );
      container.listen(screenOnProvider, (_, _) {});
      expect(container.read(screenOnProvider), isTrue);

      await container.read(settingsProvider.notifier).completeSetup();

      expect(container.read(screenOnProvider), isFalse);
    },
  );
}
