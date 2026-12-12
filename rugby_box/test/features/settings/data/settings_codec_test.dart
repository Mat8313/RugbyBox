import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/features/settings/data/settings_codec.dart';
import 'package:rugby_box/features/settings/domain/carousel_settings.dart';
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
        'setupDone': true,
        'liveLock': 'favoriteFirst',
        'carousel': {
          'intervalSeconds': 12,
          'order': <String>[],
          'hidden': <String>[],
          'home': 'favorite',
        },
      });
    });
  });

  group('settingsFromJson, document absent ou abîmé', () {
    test('sans document : premier démarrage, parcours à faire', () {
      expect(settingsFromJson(null), const Settings(setupDone: false));
    });

    test('autre chose qu’un objet : tout est perdu, parcours à refaire', () {
      expect(settingsFromJson([1, 2]), const Settings(setupDone: false));
      expect(settingsFromJson('portrait'), const Settings(setupDone: false));
    });

    test('un document d’avant le parcours : box déjà réglée', () {
      expect(settingsFromJson(<String, Object>{}).setupDone, isTrue);
    });

    test('lit le parcours terminé ou non', () {
      expect(settingsFromJson({'setupDone': false}).setupDone, isFalse);
      expect(settingsFromJson({'setupDone': true}).setupDone, isTrue);
      // Abîmé : on ne réimpose pas le parcours à qui l'a déjà fait.
      expect(settingsFromJson({'setupDone': 'non'}).setupDone, isTrue);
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

  group('page gardée en direct', () {
    test('aller-retour', () {
      const settings = Settings(liveLock: LiveLock.matches);
      final json = settingsToJson(settings);

      expect(json['liveLock'], 'matches');
      expect(settingsFromJson(json), settings);
    });

    test('absent ou inconnu : le favori d’abord', () {
      for (final value in [null, 'toujours', 3]) {
        expect(
          settingsFromJson({'liveLock': value}).liveLock,
          LiveLock.favoriteFirst,
          reason: '$value',
        );
      }
    });
  });

  group('carrousel', () {
    const carousel = CarouselSettings(
      intervalSeconds: 30,
      order: ['matches', 'favorite', 'standings:270559'],
      hidden: {'multiplex'},
      home: 'matches',
    );

    test('aller-retour', () {
      const settings = Settings(carousel: carousel);

      expect(settingsFromJson(settingsToJson(settings)), settings);
    });

    test('absent ou pas un objet : réglages par défaut', () {
      for (final value in [null, 'vite', 3]) {
        expect(
          settingsFromJson({'carousel': value}).carousel,
          const CarouselSettings(),
          reason: '$value',
        );
      }
    });

    test('chaque champ abîmé reprend sa valeur par défaut, seul', () {
      final read = settingsFromJson({
        'carousel': {
          'intervalSeconds': 'vite',
          'order': ['matches', 3, null, 'favorite'],
          'hidden': 'multiplex',
          'home': 7,
        },
      }).carousel;

      expect(read.intervalSeconds, 12);
      expect(read.order, ['matches', 'favorite']);
      expect(read.hidden, isEmpty);
      expect(read.home, 'favorite');
    });

    test('une durée qui n’est pas proposée : 12 s', () {
      for (final seconds in [7, -1, 1000]) {
        expect(
          settingsFromJson({
            'carousel': {'intervalSeconds': seconds},
          }).carousel.intervalSeconds,
          12,
          reason: '$seconds',
        );
      }
    });

    test('l’arrêt (0 s) est gardé', () {
      expect(
        settingsFromJson({
          'carousel': {'intervalSeconds': 0},
        }).carousel.interval,
        isNull,
      );
    });

    test('garde les pages masquées lisibles', () {
      expect(
        settingsFromJson({
          'carousel': {
            'hidden': ['multiplex', 2, 'standings:1'],
          },
        }).carousel.hidden,
        {'multiplex', 'standings:1'},
      );
    });
  });
}
