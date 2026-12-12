import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/match.dart';
import '../../../core/domain/team.dart';
import '../../../core/time/paris_time.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/box_palette.dart';
import '../../../core/ui/centered_message.dart';
import '../../../core/ui/club_badge.dart';
import '../../../core/ui/club_colors.dart';
import '../../../core/ui/match_labels.dart';
import '../../favorite/presentation/favorite_providers.dart';
import '../../fixtures/presentation/matches_notifier.dart';
import '../domain/lineup.dart';
import '../domain/match_event.dart';
import '../domain/match_form.dart';
import 'match_providers.dart';

/// Ouvre la page de [match] par-dessus l'écran courant.
void openMatch(BuildContext context, Match match) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => MatchPage(match: match)));

/// La page d'un match : l'affiche en haut (score ou heure), puis deux
/// onglets, la composition et le fil du match.
///
/// L'onglet ouvert d'abord dépend du match : la compo avant le coup
/// d'envoi, le fil dès qu'il a commencé.
class MatchPage extends ConsumerStatefulWidget {
  const MatchPage({super.key, required this.match});

  /// Le match tel qu'il était à l'ouverture. La page lit sa version à jour
  /// dans les matchs du jour : le score bouge en direct.
  final Match match;

  @override
  ConsumerState<MatchPage> createState() => _MatchPageState();
}

class _MatchPageState extends ConsumerState<MatchPage> {
  /// `null` tant que personne n'a touché aux onglets.
  _MatchTab? _tab;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final match = widget.match;
    final current =
        ref
            .watch(matchesProvider)
            .value
            ?.where((m) => m.id == match.id)
            .firstOrNull ??
        match;
    final MatchRef matchRef = (
      competitionId: match.competition.id,
      matchId: match.id,
    );
    final tab =
        _tab ??
        (current.status.hasScore ? _MatchTab.timeline : _MatchTab.lineup);

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(current),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final choice in _MatchTab.values)
                    Expanded(
                      child: _Tab(
                        key: ValueKey('tab-${choice.name}'),
                        label: choice.label,
                        selected: choice == tab,
                        onTap: () => setState(() => _tab = choice),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: switch (tab) {
                  _MatchTab.lineup => _LineupTab(current, matchRef),
                  _MatchTab.form => _FormTab(current, matchRef),
                  _MatchTab.timeline => _TimelineTab(current, matchRef),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les onglets de la page, dans l'ordre affiché.
enum _MatchTab {
  lineup('Composition'),
  form('Forme'),
  timeline('Fil du match');

  const _MatchTab(this.label);

  final String label;
}

/// Un onglet : un trait sous le texte quand il est ouvert.
class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? palette.foreground : palette.tile,
              width: selected ? 2.5 : 1,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? palette.foreground : palette.muted,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// L'onglet Composition. Même ordre que pour les matchs : la valeur, puis
/// l'erreur (un réessai porte l'erreur dans un `AsyncLoading`).
class _LineupTab extends ConsumerWidget {
  const _LineupTab(this.match, this.matchRef);

  final Match match;
  final MatchRef matchRef;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(matchLineupProvider(matchRef))) {
      AsyncValue(hasValue: true, :final value?) => _Lineups(match, value),
      AsyncValue(hasValue: true) => const CenteredMessage(
        'Composition pas encore annoncée.\n'
        'Elle paraît en général la veille du match.',
      ),
      AsyncValue(:final error?) => _ErrorMessage(error, 'Composition'),
      _ => const _Spinner(),
    };
  }
}

/// L'onglet Fil du match : le plus récent en haut.
class _TimelineTab extends ConsumerWidget {
  const _TimelineTab(this.match, this.matchRef);

  final Match match;
  final MatchRef matchRef;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(matchTimelineProvider(matchRef))) {
      AsyncValue(hasValue: true, :final value?) when value.isEmpty =>
        CenteredMessage(
          match.status.hasScore
              ? 'Ni point ni carton pour l’instant.'
              : 'Le fil commence au coup d’envoi.',
        ),
      AsyncValue(hasValue: true, :final value?) => ListView(
        children: [
          for (final event in value.reversed)
            TimelineRow(event: event, match: match),
        ],
      ),
      AsyncValue(:final error?) => _ErrorMessage(error, 'Fil du match'),
      _ => const _Spinner(),
    };
  }
}

/// Panne prévue : « indisponible, nouvel essai » ; bug : message neutre.
class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage(this.error, this.what);

  final Object error;
  final String what;

  @override
  Widget build(BuildContext context) => CenteredMessage(
    error is Exception
        ? '$what indisponible pour le moment.\nNouvel essai dans 1 minute.'
        : 'Un problème est survenu.',
  );
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => Center(
    child: CircularProgressIndicator(color: BoxPalette.of(context).muted),
  );
}

/// L'onglet Forme : la forme de chaque équipe, puis leurs face-à-face.
/// Trois colonnes en paysage ; empilés, avec défilement, en portrait.
class _FormTab extends ConsumerWidget {
  const _FormTab(this.match, this.matchRef);

  final Match match;
  final MatchRef matchRef;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(matchFormProvider(matchRef))) {
      AsyncValue(hasValue: true, :final value?) when value.isEmpty =>
        const CenteredMessage('Pas de forme disponible pour ce match.'),
      AsyncValue(hasValue: true, :final value?) => LayoutBuilder(
        builder: (context, constraints) {
          final sections = [
            _FormSection(team: match.homeTeam, games: value.home),
            _FormSection(team: match.awayTeam, games: value.away),
            _HeadToHeadSection(match: match, games: value.headToHead),
          ];
          if (constraints.maxWidth > constraints.maxHeight) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, section) in sections.indexed) ...[
                  if (i > 0) const SizedBox(width: 14),
                  Expanded(child: section),
                ],
              ],
            );
          }
          return ListView(
            children: [
              for (final (i, section) in sections.indexed) ...[
                if (i > 0) const SizedBox(height: 16),
                section,
              ],
            ],
          );
        },
      ),
      AsyncValue(:final error?) => _ErrorMessage(error, 'Forme'),
      _ => const _Spinner(),
    };
  }
}

/// Le titre d'un bloc de la forme : petites capitales grises.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: BoxPalette.of(context).muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// La forme d'une équipe : ses derniers matchs, du plus récent au plus
/// ancien.
class _FormSection extends StatelessWidget {
  const _FormSection({required this.team, required this.games});

  final Team team;
  final List<PastGame> games;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          'Forme · ${team.shortName}',
          trailing: ClubBadge(team, size: 22),
        ),
        if (games.isEmpty)
          const _EmptyLine('Pas de match récent')
        else
          for (final game in games) FormGameRow(game: game),
      ],
    );
  }
}

/// Une ligne grise à la place d'une liste vide.
class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Text(
      text,
      style: TextStyle(color: BoxPalette.of(context).muted, fontSize: 14),
    ),
  );
}

/// V, N ou D dans un carré vert, gris ou rouge.
class ResultChip extends StatelessWidget {
  const ResultChip(this.result, {super.key});

  final GameResult result;

  @override
  Widget build(BuildContext context) {
    final (letter, color) = switch (result) {
      GameResult.win => ('V', const Color(0xFF2E9E5B)),
      GameResult.draw => ('N', const Color(0xFF7A7F87)),
      GameResult.loss => ('D', const Color(0xFFC8372D)),
    };
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        letter,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Un match de la forme : le résultat, l'adversaire (« à » s'il recevait),
/// la compétition et la date, puis le score (l'équipe d'abord).
class FormGameRow extends StatelessWidget {
  const FormGameRow({super.key, required this.game});

  final PastGame game;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final detail = [?game.competition, shortDateLabel(game.kickoffUtc)];

    return Container(
      height: 46,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.tile)),
      ),
      child: Row(
        children: [
          ResultChip(game.result),
          const SizedBox(width: 8),
          ClubBadge(game.opponent, size: 20),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${game.atHome ? '' : 'à '}${game.opponent.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  detail.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.muted, fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${game.score} – ${game.opponentScore}',
            style: TextStyle(
              color: palette.foreground,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFeatures: tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

/// Les face-à-face : le bilan (victoires de chacun), puis chaque rencontre.
class _HeadToHeadSection extends StatelessWidget {
  const _HeadToHeadSection({required this.match, required this.games});

  final Match match;
  final List<PastGame> games;

  @override
  Widget build(BuildContext context) {
    final homeWins = games.where((g) => g.result == GameResult.win).length;
    final awayWins = games.where((g) => g.result == GameResult.loss).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          'Face-à-face',
          trailing: games.isEmpty
              ? null
              : Row(
                  children: [
                    ClubBadge(match.homeTeam, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      '$homeWins – $awayWins',
                      style: TextStyle(
                        color: BoxPalette.of(context).foreground,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ClubBadge(match.awayTeam, size: 20),
                  ],
                ),
        ),
        if (games.isEmpty)
          const _EmptyLine('Première rencontre')
        else
          for (final game in games) HeadToHeadRow(game: game, match: match),
      ],
    );
  }
}

/// Une rencontre passée : l'année, l'équipe qui recevait à gauche, le score
/// (en gras pour le vainqueur), la compétition dessous.
class HeadToHeadRow extends StatelessWidget {
  const HeadToHeadRow({super.key, required this.game, required this.match});

  /// Vue par l'équipe qui reçoit aujourd'hui.
  final PastGame game;
  final Match match;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    // Qui recevait ce jour-là, et ses points.
    final (host, hostScore, visitor, visitorScore) = game.atHome
        ? (match.homeTeam, game.score, match.awayTeam, game.opponentScore)
        : (match.awayTeam, game.opponentScore, match.homeTeam, game.score);
    TextStyle score(bool winner) => TextStyle(
      color: palette.foreground,
      fontSize: 14,
      fontWeight: winner ? FontWeight.w800 : FontWeight.w400,
      fontFeatures: tabularFigures,
    );
    final competition = game.competition;

    return Container(
      height: 46,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.tile)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Text(
              '${parisTime(game.kickoffUtc).year}',
              style: TextStyle(color: palette.muted, fontSize: 12),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClubBadge(host, size: 20),
                    const SizedBox(width: 8),
                    Text('$hostScore', style: score(hostScore > visitorScore)),
                    Text(' – ', style: score(false)),
                    Text(
                      '$visitorScore',
                      style: score(visitorScore > hostScore),
                    ),
                    const SizedBox(width: 8),
                    ClubBadge(visitor, size: 20),
                  ],
                ),
                if (competition != null)
                  Text(
                    competition,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.muted, fontSize: 10),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Le nom d'un événement, en français.
String matchEventLabel(MatchEventKind kind) => switch (kind) {
  MatchEventKind.tryScored => 'Essai',
  MatchEventKind.conversion => 'Transformation',
  MatchEventKind.penaltyGoal => 'Pénalité',
  MatchEventKind.dropGoal => 'Drop',
  MatchEventKind.penaltyTry => 'Essai de pénalité',
  MatchEventKind.yellowCard => 'Carton jaune',
  MatchEventKind.redCard => 'Carton rouge',
};

/// Une ligne du fil : la minute, l'écusson de l'équipe, ce qui s'est passé
/// et qui, puis le score juste après (en gras pour l'équipe qui marque).
class TimelineRow extends StatelessWidget {
  const TimelineRow({super.key, required this.event, required this.match});

  final MatchEvent event;
  final Match match;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final team = event.home ? match.homeTeam : match.awayTeam;
    final scores = event.kind.points > 0;
    final card = switch (event.kind) {
      MatchEventKind.yellowCard => const Color(0xFFF5C518),
      MatchEventKind.redCard => const Color(0xFFD62828),
      _ => null,
    };
    final player = event.player;

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.tile)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(
              event.clock,
              style: TextStyle(
                color: palette.muted,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                fontFeatures: tabularFigures,
              ),
            ),
          ),
          ClubBadge(team, size: 24),
          const SizedBox(width: 10),
          // Un carton : un petit rectangle de sa couleur ; des points : +5.
          SizedBox(
            width: 30,
            child: card != null
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 12,
                      height: 17,
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  )
                : Text(
                    '+${event.kind.points}',
                    style: TextStyle(
                      color: clubAccent(team.shortName),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: matchEventLabel(event.kind),
                    style: TextStyle(
                      color: palette.foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (player != null) ...[
                    const TextSpan(text: '  '),
                    TextSpan(
                      text: player,
                      style: TextStyle(color: palette.muted),
                    ),
                  ],
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14),
            ),
          ),
          if (scores)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${event.homeScore}',
                    style: TextStyle(
                      fontWeight: event.home
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                  const TextSpan(text: ' – '),
                  TextSpan(
                    text: '${event.awayScore}',
                    style: TextStyle(
                      fontWeight: event.home
                          ? FontWeight.w500
                          : FontWeight.w800,
                    ),
                  ),
                ],
              ),
              style: TextStyle(
                color: palette.foreground,
                fontSize: 15,
                fontFeatures: tabularFigures,
              ),
            ),
        ],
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
