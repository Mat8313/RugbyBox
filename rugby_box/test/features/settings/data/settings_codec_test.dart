import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/features/settings/data/settings_codec.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';

void main() {
  const custom = Settings(
    favoriteTeamId: '25922',
    orientation: ScreenOrientation.portrait,
  );

  group('settingsToJson / settingsFromJson', () {
    test('font l’aller-retour sans rien perdre', () {
      expect(settingsFromJson(settingsToJson(custom)), custom);
    });

    test('écrivent des clés lisibles à la main', () {
      expect(settingsToJson(custom), {
        'favoriteTeamId': '25922',
        'orientation': 'portrait',
        'followedCompetitionIds': defaultFollowedCompetitionIds.toList(),
      });
    });
  });

  group('settingsFromJson, document absent ou abîmé', () {
    test('rend les réglages par défaut sans document', () {
      expect(settingsFromJson(null), const Settings());
    });

    test('rend les réglages par défaut pour autre chose qu’un objet', () {
      expect(settingsFromJson([1, 2]), const Settings());
      expect(settingsFromJson('portrait'), const Settings());
    });

    test('garde chaque champ valide, même si l’autre ne l’est pas', () {
      expect(
        settingsFromJson({'favoriteTeamId': 42, 'orientation': 'portrait'}),
        const Settings(orientation: ScreenOrientation.portrait),
      );
      expect(
        settingsFromJson({'favoriteTeamId': '25922', 'orientation': 'biais'}),
        const Settings(favoriteTeamId: '25922'),
      );
    });

    test('refuse un favori qui n’est pas un club connu', () {
      expect(settingsFromJson({'favoriteTeamId': '999999'}), const Settings());
    });
  });

  group('compétitions suivies', () {
    test('aller-retour', () {
      const settings = Settings(followedCompetitionIds: {'270559', '180659'});
      final json = settingsToJson(settings);

      expect(json['followedCompetitionIds'], ['270559', '180659']);
      expect(settingsFromJson(json), settings);
    });

    test('garde les ids connus et oublie les autres', () {
      final settings = settingsFromJson({
        'followedCompetitionIds': ['270559', '999', 42],
      });

      expect(settings.followedCompetitionIds, {'270559'});
    });

    test('absent, abîmé ou vide : celles par défaut', () {
      for (final value in [
        null,
        'Top 14',
        <Object>[],
        ['999'],
      ]) {
        expect(
          settingsFromJson({'followedCompetitionIds': value})
              .followedCompetitionIds,
          defaultFollowedCompetitionIds,
          reason: '$value',
        );
      }
    });
  });
}
