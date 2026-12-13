import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/live/domain/solo_live_matches.dart';

const _favorite = '25921';

Match _match(
  String id, {
  MatchStatus status = MatchStatus.inProgress,
  String home = '1',
  String away = '2',
}) => Match(
  id: id,
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 12, 12, 20),
  status: status,
  homeTeam: Team(id: home, name: 'Club $home', shortName: 'C$home'),
  awayTeam: Team(id: away, name: 'Club $away', shortName: 'C$away'),
);

List<String> _ids(List<Match> matches) => [for (final m in matches) m.id];

void main() {
  group('soloLiveMatches', () {
    test('un match en direct sans autre page : il a la sienne', () {
      expect(_ids(soloLiveMatches([_match('a')], _favorite, const [])), ['a']);
    });

    test('seuls les matchs en direct', () {
      final today = [
        _match('prevu', status: MatchStatus.planned),
        _match('direct'),
        _match('fini', status: MatchStatus.finished),
        _match('reporte', status: MatchStatus.postponed),
        _match('annule', status: MatchStatus.canceled),
      ];
      expect(_ids(soloLiveMatches(today, _favorite, const [])), ['direct']);
    });

    test('pas le match du favori, qu’il reçoive ou se déplace', () {
      final today = [
        _match('recoit', home: _favorite),
        _match('autre'),
        _match('deplace', away: _favorite),
      ];
      expect(_ids(soloLiveMatches(today, _favorite, const [])), ['autre']);
    });

    test('pas les matchs du Multiplex', () {
      final multiplexed = [_match('m1'), _match('m2')];
      final today = [...multiplexed, _match('seul')];
      expect(_ids(soloLiveMatches(today, _favorite, multiplexed)), ['seul']);
    });

    test('plusieurs : dans l’ordre de la journée', () {
      final today = [_match('b'), _match('a'), _match('c')];
      expect(_ids(soloLiveMatches(today, _favorite, const [])), [
        'b',
        'a',
        'c',
      ]);
    });

    test('rien en direct : vide', () {
      expect(soloLiveMatches(const [], _favorite, const []), isEmpty);
    });
  });
}
