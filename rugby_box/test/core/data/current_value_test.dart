import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rugby_box/core/data/current_value.dart';

/// L'entrée du calcul : la source (démo ou ESPN, ici un simple nombre).
final _input = NotifierProvider<_Input, int>(_Input.new);

class _Input extends Notifier<int> {
  @override
  int build() => 1;

  void set(int value) => state = value;
}

/// Un calcul lent qui dépend de [_input] et peut tomber en panne.
late Completer<void> _gate;
var _failing = false;

final _doubled = FutureProvider<int>((ref) async {
  final input = ref.watch(_input);
  await _gate.future;
  if (_failing) throw Exception('panne');
  return input * 2;
}, retry: (_, _) => const Duration(minutes: 1));

void main() {
  late ProviderContainer container;

  setUp(() async {
    _gate = Completer()..complete();
    _failing = false;
    container = ProviderContainer.test();
    container.listen(_doubled, (_, _) {});
    await container.read(_doubled.future);
  });

  AsyncValue<int> current() => container.read(_doubled).current;

  test('une valeur à jour passe telle quelle', () {
    expect(current(), const AsyncData(2));
  });

  test('l’entrée a changé : plus de valeur pendant le recalcul', () async {
    _gate = Completer();
    container.read(_input.notifier).set(5);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(_doubled).value, 2, reason: 'Riverpod la garde');
    expect(current().value, isNull);
    expect(current().isLoading, isTrue);

    _gate.complete();
    await container.read(_doubled.future);
    expect(current(), const AsyncData(10));
  });

  test('une panne pendant un rafraîchissement garde la valeur', () async {
    _failing = true;
    container.invalidate(_doubled);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(current().hasError, isTrue);
    expect(current().value, 2);
  });

  test('une panne après un changement d’entrée garde l’erreur', () async {
    _failing = true;
    container.read(_input.notifier).set(5);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    // Réessai en attente : un AsyncLoading qui porte l'erreur, et la valeur
    // d'avant, qui reste la dernière connue.
    expect(container.read(_doubled).isLoading, isTrue);
    expect(current().hasError, isTrue);
    expect(current().value, 2);
  });
}
