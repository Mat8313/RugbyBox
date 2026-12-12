import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/competitions.dart';
import 'package:rugby_box/features/settings/domain/carousel_settings.dart';
import 'package:rugby_box/features/settings/domain/settings.dart';

void main() {
  const custom = Settings(
    favoriteTeamId: '25922',
    orientation: ScreenOrientation.portrait,
  );

  group('Settings', () {
    test('par défaut : Toulon, en paysage', () {
      expect(const Settings().favoriteTeamId, '25986');
      expect(const Settings().orientation, ScreenOrientation.landscape);
    });

    test('copyWith ne change que ce qu’on lui donne', () {
      expect(
        custom.copyWith(orientation: ScreenOrientation.landscape),
        const Settings(favoriteTeamId: '25922'),
      );
      expect(custom.copyWith(), custom);
    });

    test('deux réglages égaux ont le même hashCode', () {
      expect(
        const Settings(favoriteTeamId: '25922').hashCode,
        custom.copyWith(orientation: ScreenOrientation.landscape).hashCode,
      );
    });

    test('deux réglages différents ne sont pas égaux', () {
      expect(custom == const Settings(), isFalse);
      expect(
        custom == custom.copyWith(orientation: ScreenOrientation.landscape),
        isFalse,
      );
      expect(custom == custom.copyWith(favoriteTeamId: '25986'), isFalse);
    });

    test('se décrit lisiblement dans les logs', () {
      expect(custom.toString(), contains('25922'));
      expect(custom.toString(), contains('portrait'));
    });
  });

  group('Settings, parcours de premier démarrage', () {
    test('par défaut : déjà fait (seul un premier démarrage le demande)', () {
      expect(const Settings().setupDone, isTrue);
    });

    test('compte dans l’égalité et dans copyWith', () {
      const todo = Settings(setupDone: false);
      expect(todo, isNot(const Settings()));
      expect(todo.copyWith(), todo);
      expect(todo.copyWith(setupDone: true), const Settings());
      expect(todo.hashCode, const Settings(setupDone: false).hashCode);
      expect(todo.toString(), contains('setupDone: false'));
    });
  });

  group('Settings, compétitions suivies', () {
    test('par défaut : celles du catalogue', () {
      expect(
        const Settings().followedCompetitionIds,
        defaultFollowedCompetitionIds,
      );
    });

    test('compte dans l’égalité et dans copyWith', () {
      const a = Settings(followedCompetitionIds: {'270559'});
      expect(a, isNot(const Settings()));
      expect(a.copyWith(), a);
      expect(const Settings().copyWith(followedCompetitionIds: {'270559'}), a);
      expect(
        a.hashCode,
        const Settings(followedCompetitionIds: {'270559'}).hashCode,
      );
      expect(a.toString(), contains('270559'));
    });
  });

  group('Settings, page gardée en direct', () {
    test('par défaut : le favori d’abord', () {
      expect(const Settings().liveLock, LiveLock.favoriteFirst);
    });

    test('compte dans l’égalité et dans copyWith', () {
      const a = Settings(liveLock: LiveLock.off);
      expect(a, isNot(const Settings()));
      expect(a.copyWith(), a);
      expect(const Settings().copyWith(liveLock: LiveLock.off), a);
      expect(a.hashCode, const Settings(liveLock: LiveLock.off).hashCode);
      expect(a.toString(), contains('liveLock: LiveLock.off'));
    });
  });

  test('le carrousel compte dans l’égalité, copyWith et toString', () {
    const carousel = CarouselSettings(intervalSeconds: 30);
    const settings = Settings(carousel: carousel);

    expect(const Settings().carousel, const CarouselSettings());
    expect(settings, isNot(const Settings()));
    expect(settings.hashCode, isNot(const Settings().hashCode));
    expect(const Settings().copyWith(carousel: carousel), settings);
    expect(settings.copyWith().carousel, carousel);
    expect(settings.toString(), contains('intervalSeconds: 30'));
  });
}
