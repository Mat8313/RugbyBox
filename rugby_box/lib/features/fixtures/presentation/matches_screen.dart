import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/current_value.dart';
import '../../../core/domain/match.dart';
import '../../../core/time/clock_sync.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/box_palette.dart';
import '../../../core/ui/centered_message.dart';
import '../../../core/ui/club_badge.dart';
import '../../../core/ui/match_labels.dart';
import '../../../core/ui/rotating_tabs.dart';
import '../../favorite/presentation/favorite_providers.dart';
import '../../match/presentation/match_page.dart';
import '../../tutorial/presentation/tutorial_anchor.dart';
import 'matches_notifier.dart';
import 'upcoming_matches_notifier.dart';

/// Le titre de la page : « Matchs du jour », ou la prochaine journée et
/// son jour quand on la montre à la place (aucun match aujourd'hui).
/// Plusieurs compétitions : « Prochaines journées », chacune dans son
/// onglet, ses jours sur les cartes.
///
/// Dans le titre plutôt qu'au-dessus de la liste : une journée de 7 matchs
/// garde toute la hauteur et tient sans défiler.
final matchesTitleProvider = Provider<String>((ref) {
  const today = 'Matchs du jour';
  if (ref.watch(matchesProvider).current case AsyncData(value: [])) {
    final rounds = ref.watch(nextRoundsProvider).value?.rounds ?? const [];
    if (rounds.isEmpty) return today;
    if (rounds.length > 1) return 'Prochaines journées';
    final first = rounds.single.matches.first;
    final nowUtc = ref.watch(clockProvider)();
    return 'Prochaine journée · ${longDayLabel(first.kickoffUtc, nowUtc)}';
  }
  return today;
});

/// La liste des matchs du jour, avec chargement et erreur.
class MatchesScreen extends ConsumerWidget {
  const MatchesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matches = ref.watch(matchesProvider).current;
    final favoriteId = ref.watch(favoriteTeamIdProvider);
    final accent = ref.watch(favoriteAccentProvider) ?? AppColors.highlight;

    // Pas de `.when` : pendant un réessai, Riverpod 3 rend un `AsyncLoading`
    // qui porte l'erreur, et `.when` n'afficherait que la roue.
    return switch (matches) {
      // Liste vide : jour sans match (trêve, semaine sans journée). Sans ce
      // cas, l'écran resterait vide et ferait croire à une panne.
      AsyncValue(value: []) => const _NoMatchToday(),
      // Des matchs, même anciens : on les montre (erreur douce).
      AsyncValue(:final value?) => _MatchList(
        value,
        favoriteId: favoriteId,
        accent: accent,
      ),
      // Une panne prévue est relancée par `retryMatches`, pas un bug : on ne
      // promet un nouvel essai que s'il aura vraiment lieu.
      AsyncValue(:final error?) => CenteredMessage(
        error is Exception
            ? 'Matchs indisponibles pour le moment.\n'
                  'Nouvel essai dans 1 minute.'
            : 'Un problème est survenu.\nRedémarrez le boîtier.',
      ),
      _ => Center(
        child: CircularProgressIndicator(color: BoxPalette.of(context).muted),
      ),
    };
  }
}

/// Pas de match aujourd'hui : on montre la prochaine journée de chaque
/// compétition, un onglet chacune, sinon un simple message (jamais de
/// roue : il n'y a rien à attendre pour aujourd'hui).
class _NoMatchToday extends ConsumerWidget {
  const _NoMatchToday();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = ref.watch(nextRoundsProvider).value;
    if (next == null || next.rounds.isEmpty) {
      return const CenteredMessage('Pas de match aujourd’hui.');
    }

    final favoriteId = ref.watch(favoriteTeamIdProvider);
    final accent = ref.watch(favoriteAccentProvider) ?? AppColors.highlight;

    // Le jour est sur les cartes (et dans le titre pour une seule journée).
    return RotatingTabs(
      labels: [for (final round in next.rounds) round.competition.name],
      start: next.start,
      builder: (index) => _MatchList(
        next.rounds[index].matches,
        favoriteId: favoriteId,
        accent: accent,
        showDay: true,
      ),
    );
  }
}

/// Les matchs, qui se partagent toute la hauteur : une journée de 4 matchs
/// remplit l'écran autant qu'une journée de 7, sans laisser de vide en bas.
///
/// Les cartes ne grandissent pas au-delà d'une taille confortable ; s'il y
/// a trop de matchs pour l'écran, la liste défile.
class _MatchList extends StatelessWidget {
  const _MatchList(
    this.matches, {
    required this.favoriteId,
    required this.accent,
    this.showDay = false,
  });

  final List<Match> matches;
  final String favoriteId;
  final Color accent;

  /// Matchs d'un autre jour : le jour remplace « À venir ».
  final bool showDay;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Étroit (portrait) : chaque match sur deux lignes, une par équipe.
        final compact = constraints.maxWidth < 600;
        // 40 en paysage : 7 matchs tiennent sous les onglets des journées.
        final (minHeight, maxHeight) = compact ? (84.0, 118.0) : (40.0, 72.0);
        final count = matches.length;
        final share = (constraints.maxHeight - _gap * (count - 1)) / count;
        final height = math.min(share, maxHeight);

        final mixed = matches.map((m) => m.competition.id).toSet().length > 1;
        // Un appui ouvre la page du match (compositions).
        Widget tile(Match match) => TutorialAnchor(
          id: match == matches.first ? 'matches-card' : 'matches-card-other',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => openMatch(context, match),
            child: MatchTile(
              match,
              compact: compact,
              showDay: showDay,
              showCompetition: mixed,
              highlightColor:
                  match.homeTeam.id == favoriteId ||
                      match.awayTeam.id == favoriteId
                  ? accent
                  : null,
            ),
          ),
        );

        if (height < minHeight) {
          return ListView.separated(
            padding: EdgeInsets.zero,
            itemCount: count,
            separatorBuilder: (_, _) => const SizedBox(height: _gap),
            itemBuilder: (_, i) =>
                SizedBox(height: minHeight, child: tile(matches[i])),
          );
        }
        return Column(
          children: [
            for (final (i, match) in matches.indexed) ...[
              if (i > 0) const SizedBox(height: _gap),
              SizedBox(height: height, child: tile(match)),
            ],
          ],
        );
      },
    );
  }
}

/// Une carte de match.
///
/// Large : « [pastille] Toulon  7 – 10  Vannes [pastille] », état dessous.
/// Compacte : une ligne par équipe avec son score, l'état à droite.
/// Avant le coup d'envoi, l'heure de Paris prend la place du score.
class MatchTile extends StatelessWidget {
  const MatchTile(
    this.match, {
    super.key,
    this.compact = false,
    this.showDay = false,
    this.showCompetition = false,
    this.highlightColor,
  });

  final Match match;
  final bool compact;

  /// Le nom court de la compétition au-dessus du score, quand la liste en
  /// mélange plusieurs.
  final bool showCompetition;

  /// Avant le coup d'envoi, le jour (« sam. 12 ») au lieu de « À venir ».
  final bool showDay;

  /// Match du favori : fond teinté à ses couleurs. `null` pour les autres.
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final tint =
        highlightColor?.withValues(alpha: 0.16) ??
        palette.line.withValues(alpha: palette.line.a * 0.6);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 10 : 6),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: compact
          ? _CompactLayout(
              match,
              showDay: showDay,
              showCompetition: showCompetition,
            )
          : _WideLayout(
              match,
              showDay: showDay,
              showCompetition: showCompetition,
            ),
    );
  }
}

class _WideLayout extends StatelessWidget {
  const _WideLayout(
    this.match, {
    required this.showDay,
    required this.showCompetition,
  });

  final Match match;
  final bool showDay;
  final bool showCompetition;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _TeamLabel(match, home: true, align: TextAlign.right)),
        // `FittedBox` : sur une journée chargée, les lignes sont basses et le
        // score se réduit au lieu de déborder.
        SizedBox(
          width: 120,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showCompetition) _CompetitionLabel(match),
                _Score(match, fontSize: 22),
                _StatusLabel(match, showDay: showDay),
              ],
            ),
          ),
        ),
        Expanded(child: _TeamLabel(match, home: false, align: TextAlign.left)),
      ],
    );
  }
}

class _CompactLayout extends StatelessWidget {
  const _CompactLayout(
    this.match, {
    required this.showDay,
    required this.showCompetition,
  });

  final Match match;
  final bool showDay;
  final bool showCompetition;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: _build);
  }

  Widget _build(BuildContext context, BoxConstraints constraints) {
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _CompactTeamLine(match, home: true),
              _CompactTeamLine(match, home: false),
            ],
          ),
        ),
        const SizedBox(width: 12),
        // Même largeur pour toutes les cartes (les scores restent alignés),
        // mais proportionnelle : sur un écran étroit, l'état rapetisse et
        // le nom de l'équipe garde sa place.
        SizedBox(
          width: math.min(92, constraints.maxWidth * 0.24),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (showCompetition) _CompetitionLabel(match),
                if (!match.status.hasScore) _Score(match, fontSize: 20),
                _StatusLabel(match, showDay: showDay),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Pastille et nom complet, du côté du score.
class _TeamLabel extends StatelessWidget {
  const _TeamLabel(this.match, {required this.home, required this.align});

  final Match match;
  final bool home;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final team = home ? match.homeTeam : match.awayTeam;
    final name = Flexible(
      child: Text(
        team.name,
        textAlign: align,
        overflow: TextOverflow.ellipsis,
        style: _teamStyle(context, match, home: home, fontSize: 16),
      ),
    );
    const gap = SizedBox(width: 10);
    final badge = ClubBadge(team, size: 30);

    return Row(
      mainAxisAlignment: home ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: home ? [name, gap, badge] : [badge, gap, name],
    );
  }
}

/// Portrait : pastille, nom complet, score à droite.
class _CompactTeamLine extends StatelessWidget {
  const _CompactTeamLine(this.match, {required this.home});

  final Match match;
  final bool home;

  @override
  Widget build(BuildContext context) {
    final team = home ? match.homeTeam : match.awayTeam;
    final score = home ? match.homeScore : match.awayScore;
    final style = _teamStyle(context, match, home: home, fontSize: 17);

    return Row(
      children: [
        ClubBadge(team, size: 30),
        const SizedBox(width: 10),
        Expanded(
          child: Text(team.name, overflow: TextOverflow.ellipsis, style: style),
        ),
        if (match.status.hasScore)
          Text(
            '${score ?? 0}',
            style: style.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              fontFeatures: tabularFigures,
            ),
          ),
      ],
    );
  }
}

/// Le perdant d'un match terminé passe en retrait : on lit le résultat sans
/// comparer les chiffres.
TextStyle _teamStyle(
  BuildContext context,
  Match match, {
  required bool home,
  required double fontSize,
}) {
  final palette = BoxPalette.of(context);
  final score = (home ? match.homeScore : match.awayScore) ?? 0;
  final other = (home ? match.awayScore : match.homeScore) ?? 0;
  final lost = match.status == MatchStatus.finished && score < other;

  return TextStyle(
    color: lost ? palette.muted : palette.foreground,
    fontSize: fontSize,
    fontWeight: lost ? FontWeight.w500 : FontWeight.w600,
  );
}

/// « 7 – 10 », ou « 21:00 » avant le coup d'envoi.
class _Score extends StatelessWidget {
  const _Score(this.match, {required this.fontSize});

  final Match match;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final hasScore = match.status.hasScore;

    return Text(
      hasScore
          ? '${match.homeScore ?? 0} – ${match.awayScore ?? 0}'
          : kickoffLabel(match),
      style: TextStyle(
        color: hasScore ? palette.foreground : palette.muted,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        fontFeatures: tabularFigures,
      ),
    );
  }
}

/// La petite ligne d'état. En direct : un point et la phase, en rouge.
/// « CHAMPIONS CUP », petit et discret, au-dessus du score.
class _CompetitionLabel extends StatelessWidget {
  const _CompetitionLabel(this.match);

  final Match match;

  @override
  Widget build(BuildContext context) {
    return Text(
      match.competition.shortName,
      style: TextStyle(
        color: BoxPalette.of(context).muted,
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel(this.match, {required this.showDay});

  final Match match;
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final isLive = match.status == MatchStatus.inProgress;
    final label = showDay && match.status == MatchStatus.planned
        ? shortDayLabel(match.kickoffUtc)
        : matchStatusLabel(match);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLive) ...[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: palette.live,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
        ],
        Text(
          label,
          style: TextStyle(
            color: isLive ? palette.live : palette.muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
