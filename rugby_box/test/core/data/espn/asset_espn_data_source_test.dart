import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/espn/asset_espn_data_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Vérifie aussi que les assets sont bien déclarés dans pubspec.yaml.
  final source = AssetEspnDataSource(bundle: rootBundle);

  test('lit le scoreboard embarqué', () async {
    final scoreboard = await source.fetchScoreboard('270559', DateTime(2026));

    expect(scoreboard.events, isNotEmpty);
  });

  test('lit le classement embarqué', () async {
    final standings = await source.fetchStandings('270559', 2027);

    expect(standings.children, isNotEmpty);
  });

  test('ne répond que pour le Top 14 : pas de doublons des matchs', () async {
    final scoreboard = await source.fetchScoreboard('271937', DateTime(2026));
    final standings = await source.fetchStandings('271937', 2027);

    expect(scoreboard.events, isEmpty);
    expect(standings.children, isEmpty);
  });

  test('lit la feuille de match embarquée, quel que soit le match', () async {
    final summary = await source.fetchSummary('270559', '604385');

    expect(summary.rosters, hasLength(2));
  });
}
