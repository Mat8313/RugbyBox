import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/features/settings/domain/carousel_settings.dart';

void main() {
  group('CarouselSettings', () {
    test('par défaut : 12 s par page, tout affiché, le favori à l’accueil', () {
      const settings = CarouselSettings();

      expect(settings.interval, const Duration(seconds: 12));
      expect(settings.order, isEmpty);
      expect(settings.hidden, isEmpty);
      expect(settings.home, CarouselPageIds.favorite);
    });

    test('0 s : rotation arrêtée', () {
      expect(const CarouselSettings(intervalSeconds: 0).interval, isNull);
    });

    test('les durées proposées, l’arrêt en dernier', () {
      expect(carouselIntervalChoices, [8, 12, 20, 30, 60, 0]);
    });

    test('les ids gardés sur la carte ne changent jamais', () {
      expect(CarouselPageIds.favorite, 'favorite');
      expect(CarouselPageIds.multiplex, 'multiplex');
      expect(CarouselPageIds.matches, 'matches');
    });

    test('l’id d’une page de classement porte sa compétition', () {
      expect(CarouselPageIds.standings('270559'), 'standings:270559');
    });
  });

  group('arrangeCarousel', () {
    const available = ['favorite', 'multiplex', 'matches', 'standings:1'];

    test('sans réglage : l’ordre de départ', () {
      expect(arrangeCarousel(available, const CarouselSettings()), available);
    });

    test('cache les pages masquées', () {
      expect(
        arrangeCarousel(
          available,
          const CarouselSettings(hidden: {'multiplex', 'standings:1'}),
        ),
        ['favorite', 'matches'],
      );
    });

    test('suit l’ordre choisi', () {
      expect(
        arrangeCarousel(
          available,
          const CarouselSettings(
            order: ['standings:1', 'matches', 'favorite', 'multiplex'],
          ),
        ),
        ['standings:1', 'matches', 'favorite', 'multiplex'],
      );
    });

    test('une page absente de l’ordre choisi vient à la fin', () {
      expect(
        arrangeCarousel(
          ['favorite', 'matches', 'standings:1', 'standings:2'],
          const CarouselSettings(order: ['matches', 'favorite', 'standings:1']),
        ),
        ['matches', 'favorite', 'standings:1', 'standings:2'],
      );
    });

    test(
      'une page de l’ordre choisi qui n’existe pas aujourd’hui est sautée',
      () {
        expect(
          arrangeCarousel(
            ['favorite', 'matches'],
            const CarouselSettings(order: ['multiplex', 'matches', 'favorite']),
          ),
          ['matches', 'favorite'],
        );
      },
    );

    test('tout masqué : la première page quand même, jamais d’écran vide', () {
      expect(
        arrangeCarousel(
          available,
          const CarouselSettings(
            order: ['matches', 'favorite'],
            hidden: {'favorite', 'multiplex', 'matches', 'standings:1'},
          ),
        ),
        ['favorite'],
      );
    });
  });

  group('carouselHomeIndex', () {
    test('la place de la page d’accueil', () {
      expect(
        carouselHomeIndex([
          'matches',
          'standings:1',
          'favorite',
        ], const CarouselSettings(home: 'standings:1')),
        1,
      );
    });

    test('page d’accueil absente aujourd’hui : la première', () {
      expect(
        carouselHomeIndex([
          'matches',
          'favorite',
        ], const CarouselSettings(home: 'standings:9')),
        0,
      );
    });
  });

  group('modifier les réglages', () {
    const all = ['favorite', 'multiplex', 'matches', 'standings:1'];

    test('monter une page l’échange avec celle du dessus', () {
      expect(const CarouselSettings().moved(all, 'matches', -1).order, [
        'favorite',
        'matches',
        'multiplex',
        'standings:1',
      ]);
    });

    test('monter la deuxième page la met en tête', () {
      expect(const CarouselSettings().moved(all, 'multiplex', -1).order, [
        'multiplex',
        'favorite',
        'matches',
        'standings:1',
      ]);
    });

    test('descendre une page, en partant de l’ordre choisi', () {
      const settings = CarouselSettings(
        order: ['matches', 'favorite', 'multiplex', 'standings:1'],
      );

      expect(settings.moved(all, 'matches', 1).order, [
        'favorite',
        'matches',
        'multiplex',
        'standings:1',
      ]);
    });

    test('la première ne monte pas, la dernière ne descend pas', () {
      const settings = CarouselSettings(intervalSeconds: 30);

      expect(settings.moved(all, 'favorite', -1), settings);
      expect(settings.moved(all, 'standings:1', 1), settings);
      expect(settings.moved(all, 'inconnue', 1), settings);
    });

    test('masquer puis réafficher une page', () {
      final hidden = const CarouselSettings().withVisible(
        all,
        'matches',
        visible: false,
      );
      expect(hidden.hidden, {'matches'});

      expect(hidden.withVisible(all, 'matches', visible: true).hidden, isEmpty);
    });

    test('la dernière page affichée ne se masque pas', () {
      const settings = CarouselSettings(
        hidden: {'favorite', 'multiplex', 'matches'},
      );

      expect(settings.canHide(all, 'standings:1'), isFalse);
      expect(
        settings.withVisible(all, 'standings:1', visible: false),
        settings,
      );
      expect(const CarouselSettings().canHide(all, 'standings:1'), isTrue);
    });
  });
}
