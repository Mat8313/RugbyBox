import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/app/rugby_box_app.dart';
import 'package:rugby_box/app/screen_power.dart';
import 'package:rugby_box/core/config/app_config.dart';
import 'package:rugby_box/core/data/data_providers.dart';
import 'package:rugby_box/core/display/backlight.dart';

import '../support/memory_data_source.dart';

class _SpyBacklight implements Backlight {
  final calls = <bool>[];

  @override
  Future<void> setOn(bool on) async => calls.add(on);
}

/// Écran éteint jusqu'au premier appui.
class _Night extends ScreenOnNotifier {
  _Night() : super(enabled: false);

  @override
  bool build() => false;

  @override
  void wake() => state = true;
}

void main() {
  testWidgets('applique l’état au démarrage, puis rallume sur un appui', (
    tester,
  ) async {
    final backlight = _SpyBacklight();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(useMockData: false),
          ),
          espnDataSourceProvider.overrideWithValue(const StuckDataSource()),
          backlightProvider.overrideWithValue(backlight),
          screenOnProvider.overrideWith(_Night.new),
        ],
        child: const RugbyBoxApp(),
      ),
    );

    expect(backlight.calls, [false]);

    await tester.tapAt(const Offset(10, 10));
    await tester.pump();

    expect(backlight.calls, [false, true]);
  });
}
