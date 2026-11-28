import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/domain/match.dart';
import 'package:rugby_box/core/domain/team.dart';
import 'package:rugby_box/features/favorite/domain/favorite_match.dart';

const _toulon = Team(id: '25986', name: 'RC Toulon', shortName: 'RCT');
const _vannes = Team(id: '289337', name: 'RC Vannes', shortName: 'VAN');
const _lyon = Team(id: '143736', name: 'LOU Rugby', shortName: 'LOU');
const _pau = Team(id: '270567', name: 'Section Paloise', shortName: 'PAU');

Match _match(String id, Team home, Team away) => Match(
  id: id,
  competition: top14,
  kickoffUtc: DateTime.utc(2026, 9, 26, 14, 35),
  status: MatchStatus.planned,
  homeTeam: home,
  awayTeam: away,
);

void main() {
  final toulonHome = _match('1', _toulon, _vannes);
  final lyonPau = _match('2', _lyon, _pau);

  test('trouve le favori qui joue à domicile', () {
    expect(findFavoriteMatch([lyonPau, toulonHome], _toulon.id), toulonHome);
  });

  test('trouve le favori qui joue à l’extérieur', () {
    expect(findFavoriteMatch([lyonPau, toulonHome], _vannes.id), toulonHome);
  });

  test('rend null si le favori ne joue pas', () {
    expect(findFavoriteMatch([lyonPau], _toulon.id), isNull);
  });

  test('rend le premier match si le favori apparaît deux fois', () {
    // Ex. : un match reporté puis rejoué. L'ordre de la liste fait foi.
    final replayed = _match('3', _vannes, _toulon);

    expect(
      findFavoriteMatch([lyonPau, toulonHome, replayed], _toulon.id),
      toulonHome,
    );
  });

  test('rend null un jour sans match', () {
    expect(findFavoriteMatch([], _toulon.id), isNull);
  });
}
