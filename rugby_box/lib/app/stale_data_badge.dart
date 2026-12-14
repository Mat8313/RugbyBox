import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/time/clock_sync.dart';
import '../core/time/freshness.dart';
import '../core/ui/box_palette.dart';
import 'stale_data.dart';

/// Pastille « Hors ligne · mis à jour il y a 12 min », visible seulement
/// quand l'écran montre des données périmées (voir [staleSinceProvider]).
///
/// Le texte vieillit tout seul : un minuteur le recalcule chaque
/// [refresh], seulement pendant qu'il est affiché.
class StaleDataBadge extends ConsumerStatefulWidget {
  const StaleDataBadge({super.key, this.refresh = const Duration(seconds: 30)});

  final Duration refresh;

  @override
  ConsumerState<StaleDataBadge> createState() => _StaleDataBadgeState();
}

class _StaleDataBadgeState extends ConsumerState<StaleDataBadge> {
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final since = ref.watch(staleSinceProvider);
    if (since == null) {
      _ticker?.cancel();
      _ticker = null;
      return const SizedBox.shrink();
    }
    _ticker ??= Timer.periodic(widget.refresh, (_) => setState(() {}));

    final age = ref.read(clockProvider)().difference(since);
    final palette = BoxPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: palette.card.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off_rounded, size: 13, color: palette.muted),
          const SizedBox(width: 6),
          Text(
            'Hors ligne · mis à jour ${ageLabel(age)}',
            style: TextStyle(color: palette.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
