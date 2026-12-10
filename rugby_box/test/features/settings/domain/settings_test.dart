import 'package:flutter_test/flutter_test.dart';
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
}
