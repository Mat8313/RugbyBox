import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/match.dart';
import '../../../core/domain/team.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/box_palette.dart';
import '../../../core/ui/centered_message.dart';
import '../../../core/ui/club_badge.dart';
import '../../../core/ui/club_colors.dart';
import '../../../core/ui/match_labels.dart';
import '../../favorite/presentation/favorite_providers.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../domain/lineup.dart';
import 'match_lineup_provider.dart';

/// Ouvre la page de [match] par-dessus l'écran courant.
void openMatch(BuildContext context, Match match) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => MatchPage(match: match)));

/// La page d'un match : l'affiche en haut (score ou heure), puis les deux
/// compositions en formation, remplaçants en dessous.
class MatchPage extends ConsumerWidget {
  const MatchPage({super.key, required this.match});

  /// Le match tel qu'il était à l'ouverture. La page lit sa version à jour
  /// dans les matchs du jour : le score bouge en direct.
  final Match match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BoxPalette.of(context);
    final current =
        ref
            .watch(matchesProvider)
            .value
            ?.where((m) => m.id == match.id)
            .firstOrNull ??
        match;
    final lineup = ref.watch(
      matchLineupProvider((
        competitionId: match.competition.id,
        matchId: match.id,
      )),
    );

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(current),
              const SizedBox(height: 8),
              Expanded(
                // Même ordre que pour les matchs : la valeur, puis l'erreur
                // (un réessai porte l'erreur dans un `AsyncLoading`).
                child: switch (lineup) {
                  AsyncValue(hasValue: true, :final value?) => _Lineups(
                    current,
                    value,
                  ),
                  AsyncValue(hasValue: true) => const CenteredMessage(
                    'Composition pas encore annoncée.\n'
                    'Elle paraît en général la veille du match.',
                  ),
                  AsyncValue(:final error?) => CenteredMessage(
                    error is Exception
                        ? 'Composition indisponible pour le moment.\n'
                              'Nouvel essai dans 1 minute.'
                        : 'Un problème est survenu.',
                  ),
                  _ => Center(
                    child: CircularProgressIndicator(color: palette.muted),
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// L'affiche : chaque équipe (écusson, nom dessous), et au milieu la
/// compétition, le score (ou l'heure) et l'état.
///
/// Large : « Retour » sur la même ligne, équilibré à droite pour garder le
/// score au centre. Étroit (portrait) : « Retour » sur sa propre ligne, les
/// équipes prennent toute la largeur.
class _Header extends StatelessWidget {
  const _Header(this.match);

  final Match match;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final back = IconButton(
      tooltip: 'Retour',
      iconSize: 30,
      color: palette.foreground,
      onPressed: () => Navigator.of(context).maybePop(),
      icon: const Icon(Icons.arrow_back_rounded),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 600;
        final teams = Row(
          children: [
            Expanded(child: _HeaderTeam(match.homeTeam)),
            SizedBox(width: narrow ? 100 : 150, child: _HeaderScore(match)),
            Expanded(child: _HeaderTeam(match.awayTeam)),
          ],
        );
        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [back, teams],
          );
        }
        return Row(
          children: [
            back,
            Expanded(child: teams),
            // La largeur du bouton « Retour » : le score reste au centre.
            const SizedBox(width: 48),
          ],
        );
      },
    );
  }
}

/// Une équipe de l'affiche : l'écusson, et le nom en entier dessous (sur
/// deux lignes s'il le faut, « ASM Clermont Auvergne »).
class _HeaderTeam extends StatelessWidget {
  const _HeaderTeam(this.team);

  final Team team;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClubBadge(team, size: 36),
        const SizedBox(height: 4),
        Text(
          team.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: BoxPalette.of(context).foreground,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 1.15,
          ),
        ),
      ],
    );
  }
}

/// « CHAMPIONS CUP », le score (ou l'heure), puis l'état (en rouge en
/// direct).
class _HeaderScore extends StatelessWidget {
  const _HeaderScore(this.match);

  final Match match;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final isLive = match.status == MatchStatus.inProgress;
    final small = TextStyle(
      color: palette.muted,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
    );

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(match.competition.shortName, style: small),
          Text(
            match.status.hasScore
                ? '${match.homeScore ?? 0} – ${match.awayScore ?? 0}'
                : kickoffLabel(match),
            style: TextStyle(
              color: palette.foreground,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              fontFeatures: tabularFigures,
            ),
          ),
          Text(
            match.status == MatchStatus.planned
                ? shortDayLabel(match.kickoffUtc)
                : matchStatusLabel(match),
            style: small.copyWith(color: isLive ? palette.live : palette.muted),
          ),
        ],
      ),
    );
  }
}

/// Une équipe en grand, l'autre d'un appui sur le sélecteur au-dessus.
///
/// D'abord le favori s'il joue, sinon l'équipe qui reçoit. Le choix est un
/// état de l'écran (il n'a pas à survivre à la fermeture de la page) : un
/// simple `State`, pas un provider.
class _Lineups extends ConsumerStatefulWidget {
  const _Lineups(this.match, this.lineup);

  final Match match;
  final MatchLineup lineup;

  @override
  ConsumerState<_Lineups> createState() => _LineupsState();
}

class _LineupsState extends ConsumerState<_Lineups> {
  /// `null` tant que personne n'a touché au sélecteur.
  bool? _away;

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    final away =
        _away ?? match.awayTeam.id == ref.watch(favoriteTeamIdProvider);
    final team = away ? match.awayTeam : match.homeTeam;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final (isAway, side) in [
              (false, match.homeTeam),
              (true, match.awayTeam),
            ])
              Expanded(
                child: _SwitchButton(
                  key: ValueKey(isAway ? 'switch-away' : 'switch-home'),
                  team: side,
                  selected: isAway == away,
                  onTap: () => setState(() => _away = isAway),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: _TeamSheet(
              key: ValueKey(team.id),
              team: team,
              lineup: away ? widget.lineup.away : widget.lineup.home,
            ),
          ),
        ),
      ],
    );
  }
}

/// Un bouton du sélecteur : écusson et nom, plein aux couleurs du club
/// quand c'est l'équipe affichée.
class _SwitchButton extends StatelessWidget {
  const _SwitchButton({
    super.key,
    required this.team,
    required this.selected,
    required this.onTap,
  });

  final Team team;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final accent = clubAccent(team.shortName);
    final onAccent = _onColor(accent);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: selected ? accent : palette.tile,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ClubBadge(team, size: 24),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    team.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? onAccent : palette.foreground,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Les lignes de la formation, des avants vers l'arrière.
const _formation = [
  [1, 2, 3],
  [4, 5],
  [6, 8, 7],
  [9, 10],
  [12, 13],
  [11, 15, 14],
];

/// La feuille d'une équipe : la formation des titulaires, et le banc à
/// droite (paysage) ou dessous (portrait).
class _TeamSheet extends StatelessWidget {
  const _TeamSheet({super.key, required this.team, required this.lineup});

  final Team team;
  final TeamLineup lineup;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final accent = clubAccent(team.shortName);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final landscape = constraints.maxWidth > constraints.maxHeight;
          final formation = Column(
            children: [
              for (final line in _formation)
                Expanded(
                  child: Row(
                    children: [
                      for (final number in line)
                        Expanded(
                          child: LineupSpot(
                            number: number,
                            player: lineup.player(number),
                            accent: accent,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
          final title = Text(
            'REMPLAÇANTS',
            style: TextStyle(
              color: palette.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          );
          final bench = [
            for (final p in lineup.replacements)
              _BenchPlayer(player: p, accent: accent),
          ];

          if (landscape) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: formation),
                const SizedBox(width: 12),
                SizedBox(
                  width: 190,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title,
                      const SizedBox(height: 4),
                      for (final player in bench) Expanded(child: player),
                    ],
                  ),
                ),
              ],
            );
          }
          // Portrait : le banc en deux colonnes sous la formation.
          final half = (bench.length / 2).ceil();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: formation),
              const SizedBox(height: 8),
              title,
              const SizedBox(height: 4),
              SizedBox(
                height: 26.0 * half,
                child: Row(
                  children: [
                    for (final column in [bench.take(half), bench.skip(half)])
                      Expanded(
                        child: Column(
                          children: [
                            for (final player in column)
                              Expanded(child: player),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Un remplaçant : petit numéro et nom de famille.
class _BenchPlayer extends StatelessWidget {
  const _BenchPlayer({required this.player, required this.accent});

  final LineupPlayer player;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _NumberDisc(number: player.number, accent: accent, size: 20),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            player.lastName,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: BoxPalette.of(context).foreground,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// Un poste de la formation : le numéro dans un rond aux couleurs du club
/// (la place d'une photo plus tard), le nom de famille et le poste. Un
/// poste vide (ESPN n'a pas ce numéro) garde sa place, avec un tiret.
class LineupSpot extends StatelessWidget {
  const LineupSpot({
    super.key,
    required this.number,
    required this.player,
    required this.accent,
  });

  final int number;
  final LineupPlayer? player;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _NumberDisc(number: number, accent: accent, size: 30),
        const SizedBox(width: 7),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                player == null ? '–' : player!.lastName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                positionName(number),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.muted, fontSize: 10),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Le numéro dans un rond aux couleurs du club.
class _NumberDisc extends StatelessWidget {
  const _NumberDisc({
    required this.number,
    required this.accent,
    required this.size,
  });

  final int number;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
      child: Text(
        '$number',
        style: TextStyle(
          color: _onColor(accent),
          fontSize: size * 0.45,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Noir sur une couleur claire (jaune de Clermont), blanc sinon.
Color _onColor(Color background) =>
    background.computeLuminance() > 0.5 ? Colors.black : Colors.white;
