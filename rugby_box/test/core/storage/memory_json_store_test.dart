import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/storage/json_store.dart';

void main() {
  group('MemoryJsonStore', () {
    test('rend null pour un nom jamais écrit, puis ce qu’on a écrit', () async {
      final store = MemoryJsonStore();

      expect(await store.read('a'), isNull);
      await store.write('a', {'v': 1});
      expect(await store.read('a'), {'v': 1});
    });

    test(
      'rend une copie : modifier la valeur lue ne change pas le store',
      () async {
        final store = MemoryJsonStore();
        await store.write('a', {'v': 1});

        ((await store.read('a'))! as Map<String, dynamic>)['v'] = 2;

        expect(await store.read('a'), {'v': 1});
      },
    );
  });
}
