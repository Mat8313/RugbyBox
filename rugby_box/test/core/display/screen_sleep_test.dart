import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/display/screen_sleep.dart';

void main() {
  // Décembre : Paris = UTC + 1.
  DateTime parisAt(int hour, int minute) => DateTime.utc(
    2026,
    12,
    11,
    hour,
    minute,
  ).subtract(const Duration(hours: 1));

  group('SleepWindow', () {
    const window = SleepWindow();

    test('de 1 h à 7 h par défaut', () {
      expect(window.start, const Duration(hours: 1));
      expect(window.end, const Duration(hours: 7));
    });

    test('contient ses bornes de début, pas de fin', () {
      expect(window.contains(const Duration(hours: 1)), isTrue);
      expect(window.contains(const Duration(hours: 3, minutes: 30)), isTrue);
      expect(window.contains(const Duration(hours: 6, minutes: 59)), isTrue);
      expect(window.contains(const Duration(hours: 7)), isFalse);
      expect(window.contains(const Duration(minutes: 59)), isFalse);
      expect(window.contains(const Duration(hours: 12)), isFalse);
    });

    test('une plage qui passe minuit', () {
      const late = SleepWindow(
        start: Duration(hours: 23),
        end: Duration(hours: 6),
      );
      expect(late.contains(const Duration(hours: 23, minutes: 30)), isTrue);
      expect(late.contains(const Duration(hours: 2)), isTrue);
      expect(late.contains(const Duration(hours: 6)), isFalse);
      expect(late.contains(const Duration(hours: 22)), isFalse);
      expect(late.contains(const Duration(hours: 23)), isTrue);
    });

    test('début = fin : plage vide (jamais éteint)', () {
      const none = SleepWindow(
        start: Duration(hours: 1),
        end: Duration(hours: 1),
      );
      expect(none.contains(const Duration(hours: 1)), isFalse);
      expect(none.contains(const Duration(hours: 12)), isFalse);
    });
  });

  group('isScreenOn', () {
    bool on({
      required DateTime nowUtc,
      bool clockSynced = true,
      bool liveMatch = false,
      DateTime? lastTouchUtc,
    }) => isScreenOn(
      nowUtc: nowUtc,
      clockSynced: clockSynced,
      liveMatch: liveMatch,
      lastTouchUtc: lastTouchUtc,
    );

    test('allumé le jour, éteint la nuit (heure de Paris)', () {
      expect(on(nowUtc: parisAt(0, 59)), isTrue);
      expect(on(nowUtc: parisAt(1, 0)), isFalse);
      expect(on(nowUtc: parisAt(6, 59)), isFalse);
      expect(on(nowUtc: parisAt(7, 0)), isTrue);
    });

    test('reste allumé pendant un match en direct', () {
      expect(on(nowUtc: parisAt(2, 0), liveMatch: true), isTrue);
    });

    test('un appui le rallume 2 minutes', () {
      final now = parisAt(3, 0);
      expect(
        on(
          nowUtc: now,
          lastTouchUtc: now.subtract(const Duration(seconds: 119)),
        ),
        isTrue,
      );
      expect(
        on(nowUtc: now, lastTouchUtc: now.subtract(const Duration(minutes: 2))),
        isFalse,
      );
      expect(wakeDuration, const Duration(minutes: 2));
    });

    test('horloge pas encore réglée : allumé dans le doute', () {
      expect(on(nowUtc: parisAt(3, 0), clockSynced: false), isTrue);
    });
  });
}
