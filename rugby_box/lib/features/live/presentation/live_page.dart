import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/current_value.dart';
import '../../../core/domain/match.dart';
import '../../../core/ui/box_palette.dart';
import '../../../core/ui/centered_message.dart';
import '../../../core/ui/page_parts.dart';
import '../../favorite/presentation/favorite_providers.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../../match/presentation/match_page.dart';
import '../../match/presentation/match_providers.dart';
import '../../multiplex/domain/multiplex_matches.dart';
import '../../multiplex/presentation/multiplex_page.dart';
import '../domain/solo_live_matches.dart';

/// Les matchs de la page Direct (vide si aucun) : en direct, sans être
/// celui du favori ni dans le Multiplex. Le carrousel n'affiche la page que
/// si la liste n'est pas vide.
///
/// Le Multiplex est recalculé ici ([multiplexMatches], une fonction pure)
/// plutôt que lu dans `multiplexProvider` : celui-ci lit déjà le favori, et
/// ce losange de dépendances faisait se rafraîchir le provider pendant la
/// construction des widgets, au retour des réglages (erreur de Flutter).
final soloLiveProvider = Provider<List<Match>>((ref) {
  final today = ref.watch(matchesProvider).current.value ?? const [];
  final favoriteId = ref.watch(favoriteTeamIdProvider);
  return soloLiveMatches(
    today,
    favoriteId,
    multiplexMatches(today, favoriteId),
  );
});

/// Les pages de direct à montrer : le Multiplex, le Direct.
///
/// Calculé d'un coup depuis les matchs et le favori, avec les fonctions
/// pures, sans lire `multiplexProvider` ni [soloLiveProvider] : ces deux-là
/// lisent déjà le favori, et un carrousel qui l'atteignait par deux chemins
/// se rafraîchissait pendant la construction des widgets, au retour des
/// réglages (erreur de Flutter). Un record se compare par valeur : rien ne
/// bouge tant que les deux réponses restent les mêmes.
final livePagesProvider = Provider<({bool multiplex, bool live})>((ref) {
  final today = ref.watch(matchesProvider).current.value ?? const [];
  final favoriteId = ref.watch(favoriteTeamIdProvider);
  final multiplex = multiplexMatches(today, favoriteId);
  return (
    multiplex: multiplex.isNotEmpty,
    live: soloLiveMatches(today, favoriteId, multiplex).isNotEmpty,
  );
});

/// Combien d'événements du fil la page montre au plus, les plus récents
/// (ceux du bas sont coupés s'ils ne tiennent pas).
const liveTimelineLength = 6;

/// La page Direct : un match en grand (la carte du Multiplex) et ses
/// derniers événements. Plusieurs matchs : ils tournent, un toutes les
/// [interval] (le carrousel lui laisse une durée par match). Un appui sur
/// la carte ouvre la page complète du match.
class LivePage extends ConsumerStatefulWidget {
  const LivePage({super.key, this.interval = const Duration(seconds: 12)});

  final Duration interval;

  @override
  ConsumerState<LivePage> createState() => _LivePageState();
}

class _LivePageState extends ConsumerState<LivePage> {
  /// Le match montré (par `Match.id`). `null` : le premier.
  String? _shownId;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) => _showNext());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _showNext() {
    final matches = ref.read(soloLiveProvider);
    if (matches.length < 2) return;
    final current = matches.indexWhere((match) => match.id == _shownId);
    // Introuvable (-1) : c'était le premier, par défaut.
    final next = matches[(current < 0 ? 1 : current + 1) % matches.length];
    setState(() => _shownId = next.id);
  }

  @override
  Widget build(BuildContext context) {
    final matches = ref.watch(soloLiveProvider);
    if (matches.isEmpty) return const SizedBox.shrink();
    final match =
        matches.where((m) => m.id == _shownId).firstOrNull ?? matches.first;
    final position = matches.indexOf(match);

    final card = KeyedSubtree(
      key: const Key('live-card'),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, ?current]),
        child: MultiplexCard(
          key: ValueKey(match.id),
          match: match,
          big: true,
          onTap: () => openMatch(context, match),
        ),
      ),
    );
    final timeline = _LiveTimeline(
      key: ValueKey('timeline-${match.id}'),
      match: match,
      position: matches.length > 1 ? (position + 1, matches.length) : null,
    );

    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth > constraints.maxHeight
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 1, child: card),
                const SizedBox(width: 10),
                Expanded(flex: 1, child: timeline),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: card),
                const SizedBox(height: 10),
                Expanded(flex: 2, child: timeline),
              ],
            ),
    );
  }
}

/// Les derniers événements du match, le plus récent en haut, dans une
/// tuile. [position] : « 1 / 2 » quand la page fait tourner plusieurs
/// matchs.
class _LiveTimeline extends ConsumerWidget {
  const _LiveTimeline({super.key, required this.match, this.position});

  final Match match;
  final (int, int)? position;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BoxPalette.of(context);
    final MatchRef matchRef = (
      competitionId: match.competition.id,
      matchId: match.id,
    );
    final heading = TextStyle(
      color: palette.muted,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.8,
    );

    final body = switch (ref.watch(matchTimelineProvider(matchRef))) {
      AsyncValue(hasValue: true, :final value?) when value.isEmpty =>
        const CenteredMessage('Ni point ni carton pour l’instant.'),
      // Une liste qui ne défile pas : les lignes qui ne tiennent pas sont
      // coupées, sans erreur de débordement (une Column en lèverait une).
      AsyncValue(hasValue: true, :final value?) => ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          for (final event in value.reversed.take(liveTimelineLength))
            TimelineRow(event: event, match: match),
        ],
      ),
      AsyncValue(:final error?) => UnavailableMessage(error, 'Fil du match'),
      _ => const PageSpinner(),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.tile,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('FIL DU MATCH', style: heading)),
                if (position case (final at, final of))
                  Text('$at / $of', style: heading),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
