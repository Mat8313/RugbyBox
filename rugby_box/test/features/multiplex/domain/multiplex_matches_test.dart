import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/multiplex/domain/multiplex_matches.dart';

const _favorite = '25986';

/// 16 h 35 et 21 h à Paris, le samedi 12/12.
final _afternoon = DateTime.utc(2026, 12, 12, 15, 35);
final _evening = DateTime.utc(2026, 12, 12, 20);

int _next = 0;

Match _match(MatchStatus status, {DateTime? kickoffUtc, String home = 'x'}) {
  final id = '${_next++}';
  return Match(
    id: id,
    competition: top14,
    kickoffUtc: kickoffUtc ?? _afternoon,
    status: status,
    homeTeam: Team(id: home == 'x' ? 'h$id' : home, name: 'H', shortName: 'H'),
    awayTeam: Team(id: 'a$id', name: 'A', shortName: 'A'),
  );
}

void main() {
  group('multiplexMatches', () {
    test('rien sans match', () {
      expect(multiplexMatches([], _favorite), isEmpty);
    });

    test('tout le créneau dès qu’un match y est en direct', () {
      final live = _match(MatchStatus.inProgress);
      final done = _match(MatchStatus.finished);
      final late = _match(MatchStatus.planned);

      expect(multiplexMatches([live, done, late], _favorite), [
        live,
        done,
        late,
      ]);
    });

    test('rien si un seul match est en direct dans son créneau', () {
      expect(
        multiplexMatches([_match(MatchStatus.inProgress)], _favorite),
        isEmpty,
      );
    });

    test('rien quand le créneau est fini ou pas commencé', () {
      expect(
        multiplexMatches([
          _match(MatchStatus.finished),
          _match(MatchStatus.finished),
        ], _favorite),
        isEmpty,
      );
      expect(
        multiplexMatches([
          _match(MatchStatus.planned),
          _match(MatchStatus.planned),
        ], _favorite),
        isEmpty,
      );
    });

    test('laisse de côté les matchs des autres créneaux', () {
      final a = _match(MatchStatus.inProgress);
      final b = _match(MatchStatus.inProgress);
      final evening = _match(MatchStatus.planned, kickoffUtc: _evening);

      expect(multiplexMatches([a, evening, b], _favorite), [a, b]);
    });

    test('met le favori en premier', () {
      final other = _match(MatchStatus.inProgress);
      final favorite = _match(MatchStatus.inProgress, home: _favorite);

      expect(multiplexMatches([other, favorite], _favorite), [favorite, other]);
    });

    group('deux créneaux en direct à la fois', () {
      test('celui du favori l’emporte', () {
        final a1 = _match(MatchStatus.inProgress);
        final a2 = _match(MatchStatus.inProgress);
        final a3 = _match(MatchStatus.inProgress);
        final e1 = _match(
          MatchStatus.inProgress,
          kickoffUtc: _evening,
          home: _favorite,
        );
        final e2 = _match(MatchStatus.finished, kickoffUtc: _evening);

        expect(multiplexMatches([a1, a2, a3, e1, e2], _favorite), [e1, e2]);
      });

      test('celui du favori l’emporte, qu’il soit listé avant ou après', () {
        final e1 = _match(
          MatchStatus.inProgress,
          kickoffUtc: _evening,
          home: _favorite,
        );
        final e2 = _match(MatchStatus.finished, kickoffUtc: _evening);
        final a1 = _match(MatchStatus.inProgress);
        final a2 = _match(MatchStatus.inProgress);
        final a3 = _match(MatchStatus.inProgress);

        expect(multiplexMatches([e1, e2, a1, a2, a3], _favorite), [e1, e2]);
      });

      test('compte les matchs en direct, pas tous les matchs, avant '
          'l’heure', () {
        // L'après-midi : 2 en direct sur 2. Le soir, plus récent : 1 en
        // direct sur 3.
        final a1 = _match(MatchStatus.inProgress);
        final a2 = _match(MatchStatus.inProgress);
        final e1 = _match(MatchStatus.inProgress, kickoffUtc: _evening);
        final e2 = _match(MatchStatus.finished, kickoffUtc: _evening);
        final e3 = _match(MatchStatus.finished, kickoffUtc: _evening);

        expect(multiplexMatches([a1, a2, e1, e2, e3], _favorite), [a1, a2]);
        expect(multiplexMatches([e1, e2, e3, a1, a2], _favorite), [a1, a2]);
      });

      test('sinon, celui qui a le plus de matchs en direct', () {
        final a1 = _match(MatchStatus.inProgress);
        final a2 = _match(MatchStatus.finished);
        final e1 = _match(MatchStatus.inProgress, kickoffUtc: _evening);
        final e2 = _match(MatchStatus.inProgress, kickoffUtc: _evening);

        expect(multiplexMatches([a1, a2, e1, e2], _favorite), [e1, e2]);
      });

      test('à égalité, le plus récent', () {
        final a1 = _match(MatchStatus.inProgress);
        final a2 = _match(MatchStatus.inProgress);
        final e1 = _match(MatchStatus.inProgress, kickoffUtc: _evening);
        final e2 = _match(MatchStatus.inProgress, kickoffUtc: _evening);

        expect(multiplexMatches([e1, e2, a1, a2], _favorite), [e1, e2]);
        expect(multiplexMatches([a1, a2, e1, e2], _favorite), [e1, e2]);
      });

      test('un créneau trop petit ne compte pas', () {
        final alone = _match(
          MatchStatus.inProgress,
          kickoffUtc: _evening,
          home: _favorite,
        );
        final a1 = _match(MatchStatus.inProgress);
        final a2 = _match(MatchStatus.finished);

        expect(multiplexMatches([alone, a1, a2], _favorite), [a1, a2]);
      });
    });
  });
}
