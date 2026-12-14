import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/current_value.dart';
import '../../../core/domain/match.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/box_palette.dart';
import '../../../core/ui/club_badge.dart';
import '../../../core/ui/match_labels.dart';
import '../../favorite/presentation/favorite_providers.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../../tutorial/domain/tutorial_script.dart';
import '../../tutorial/presentation/tutorial_anchor.dart';
import '../../tutorial/presentation/tutorial_notifier.dart';
import '../domain/multiplex_matches.dart';

/// Les matchs du multiplex (vide hors des créneaux en direct). Le
/// carrousel n'affiche la page que si la liste n'est pas vide.
final multiplexProvider = Provider<List<Match>>((ref) {
  final today = ref.watch(matchesProvider).current.value ?? const [];
  return multiplexMatches(today, ref.watch(favoriteTeamIdProvider));
});

/// Temps passé par chaque match en grand.
const multiplexRotation = Duration(seconds: 6);

/// Le multiplex : un match en grand, les autres en petit. Le grand change
/// toutes les [multiplexRotation] ; un appui sur un petit le met en grand,
/// et un match qui marque y passe tout seul.
class MultiplexPage extends ConsumerStatefulWidget {
  const MultiplexPage({super.key});

  @override
  ConsumerState<MultiplexPage> createState() => _MultiplexPageState();
}

class _MultiplexPageState extends ConsumerState<MultiplexPage> {
  /// Le match en grand (par `Match.id`). `null` : le premier de la liste.
  String? _bigId;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(multiplexRotation, (_) => _showNext());
  }

  void _showNext() {
    final matches = ref.read(multiplexProvider);
    if (matches.isEmpty) return;
    final current = matches.indexWhere((match) => match.id == _bigId);
    // Introuvable (-1) : le grand était le premier par défaut.
    final next = matches[(current < 0 ? 1 : current + 1) % matches.length];
    setState(() => _bigId = next.id);
  }

  /// Met [id] en grand, et lui laisse un tour complet.
  void _enlarge(String id) {
    setState(() => _bigId = id);
    _restartTimer();
  }

  @override
  Widget build(BuildContext context) {
    // Un match dont le total monte vient de marquer : il passe en grand. Un
    // score qui recule (correction d'ESPN) ne déclenche rien.
    ref.listen(multiplexProvider, (previous, next) {
      for (final match in next) {
        final before = previous?.where((old) => old.id == match.id).firstOrNull;
        if (before != null && _total(match) > _total(before)) {
          _enlarge(match.id);
        }
      }
    });

    final matches = ref.watch(multiplexProvider);
    if (matches.isEmpty) return const SizedBox.shrink();

    final favoriteId = ref.watch(favoriteTeamIdProvider);
    final accent = ref.watch(favoriteAccentProvider);
    final big =
        matches.where((match) => match.id == _bigId).firstOrNull ??
        matches.first;
    final smalls = [
      for (final match in matches)
        if (match.id != big.id) match,
    ];

    Color? highlight(Match match) =>
        match.homeTeam.id == favoriteId || match.awayTeam.id == favoriteId
        ? accent
        : null;

    final bigCard = KeyedSubtree(
      key: const Key('multiplex-big'),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        // Par défaut, l'ancien et le nouveau sont centrés à leur taille
        // naturelle : ici, la carte remplit toute la place du grand.
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, ?current]),
        child: MultiplexCard(
          key: ValueKey(big.id),
          match: big,
          big: true,
          highlight: highlight(big),
        ),
      ),
    );
    final smallCards = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, match) in smalls.indexed) ...[
          if (i > 0) const SizedBox(height: 8),
          Expanded(
            child: TutorialAnchor(
              id: i == 0 ? 'multiplex-small' : 'multiplex-small-$i',
              child: MultiplexCard(
                key: ValueKey(match.id),
                match: match,
                big: false,
                highlight: highlight(match),
                onTap: () {
                  _enlarge(match.id);
                  reportTutorial(context, TutorialAction.multiplexEnlarged);
                },
              ),
            ),
          ),
        ],
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth > constraints.maxHeight
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: bigCard),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: smallCards),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: bigCard),
                const SizedBox(height: 10),
                Expanded(flex: 2, child: smallCards),
              ],
            ),
    );
  }
}

int _total(Match match) => (match.homeScore ?? 0) + (match.awayScore ?? 0);

/// Une carte du multiplex.
///
/// En grand : l'état, puis une ligne par équipe (pastille, nom, score).
/// En petit : les deux pastilles autour du score, l'état dessous.
/// Le match du favori est cerclé de sa couleur.
class MultiplexCard extends StatelessWidget {
  const MultiplexCard({
    super.key,
    required this.match,
    required this.big,
    this.highlight,
    this.onTap,
  });

  final Match match;
  final bool big;
  final Color? highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return Material(
      color: highlight?.withValues(alpha: 0.14) ?? palette.tile,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(big ? 20 : 14),
        side: BorderSide(
          color: highlight ?? Colors.transparent,
          width: highlight == null ? 0 : 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(big ? 18 : 8),
          // Le grand remplit sa carte ; les petits ne font que rapetisser
          // si l'écran est plus petit que prévu (jamais de débordement).
          child: FittedBox(
            fit: big ? BoxFit.contain : BoxFit.scaleDown,
            child: big ? _BigContent(match) : _SmallContent(match),
          ),
        ),
      ),
    );
  }
}

class _BigContent extends StatelessWidget {
  const _BigContent(this.match);

  final Match match;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);

    Widget line(bool home) {
      final team = home ? match.homeTeam : match.awayTeam;
      final score = home ? match.homeScore : match.awayScore;
      return Row(
        children: [
          ClubBadge(team, size: 44),
          const SizedBox(width: 14),
          SizedBox(
            width: 250,
            child: Text(
              team.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.foreground,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 70,
            child: Text(
              '${score ?? 0}',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: palette.foreground,
                fontSize: 40,
                fontWeight: FontWeight.w700,
                fontFeatures: tabularFigures,
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Status(match, fontSize: 13),
        const SizedBox(height: 12),
        line(true),
        const SizedBox(height: 10),
        line(false),
      ],
    );
  }
}

class _SmallContent extends StatelessWidget {
  const _SmallContent(this.match);

  final Match match;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClubBadge(match.homeTeam, size: 30),
            const SizedBox(width: 12),
            Text(
              '${match.homeScore ?? 0} – ${match.awayScore ?? 0}',
              style: TextStyle(
                color: palette.foreground,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                fontFeatures: tabularFigures,
              ),
            ),
            const SizedBox(width: 12),
            ClubBadge(match.awayTeam, size: 30),
          ],
        ),
        const SizedBox(height: 4),
        _Status(match, fontSize: 11),
      ],
    );
  }
}

/// L'état du match ; en direct, un point rouge devant la phase.
class _Status extends StatelessWidget {
  const _Status(this.match, {required this.fontSize});

  final Match match;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final isLive = match.status == MatchStatus.inProgress;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLive) ...[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: palette.live,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
        ],
        Text(
          matchStatusLabel(match).toUpperCase(),
          style: TextStyle(
            color: isLive ? palette.live : palette.muted,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}
