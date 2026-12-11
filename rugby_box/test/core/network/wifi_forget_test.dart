import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/network/wifi_forget.dart';

void main() {
  test('sans bootstrap (PC, tests) : rien n’est oublié', () async {
    final container = ProviderContainer.test();

    final forget = container.read(wifiForgetProvider);

    expect(forget, isA<NoWifiForget>());
    expect(await forget.forgetNetworks(), isFalse);
  });
}
