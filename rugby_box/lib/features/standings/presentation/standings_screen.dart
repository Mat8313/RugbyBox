import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/competitions.dart';
import '../../../core/domain/competition.dart';
import '../../../core/domain/standing_row.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/box_palette.dart';
import '../../../core/ui/centered_message.dart';
import '../../../core/ui/club_badge.dart';
import '../../favorite/presentation/favorite_providers.dart';
import '../../team/presentation/team_page.dart';
import '../../tutorial/presentation/tutorial_anchor.dart';
import '../domain/live_standings.dart';
import '../domain/standings_pages.dart';
import 'live_standings_provider.dart';
import 'standings_notifier.dart';

/// Au-delà, en paysage, le classement passe sur deux colonnes.
const maxSingleColumnRows = 8;

/// Le classement : rang, équipe, matchs joués, différence, points.
///
/// Pendant les matchs de la compétition, le classement provisoire
/// ([liveStandingsProvider]) remplace l'officiel.
///
/// Des poules tournent toutes seules, une toutes les [poolInterval] : celle
/// du favori d'abord (voir [standingGroups]).
class StandingsScreen extends ConsumerWidget {
  const StandingsScreen({
    super.key,
    this.competition = top14,
    this.poolInterval = const Duration(seconds: 12),
  });

  final Competition competition;

  /// Temps passé sur chaque poule.
  final Duration poolInterval;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final standings = ref.watch(standingsProvider(competition));
    final favoriteId = ref.watch(favoriteTeamIdProvider);
    final accent = ref.watch(favoriteAccentProvider) ?? AppColors.highlight;
    final live = ref.watch(liveStandingsProvider(competition));

    // Même ordre que l'écran des matchs (pas de `.when`) : valeur d'abord,
    // même ancienne, puis erreur, puis roue.
    return switch (standings) {
      AsyncValue(value: []) => const CenteredMessage(
        'Classement pas encore publié.',
      ),
      AsyncValue(:final value?) => _PoolRotation(
        groups: standingGroups(
          live == null ? value : [for (final s in live) s.row],
          favoriteId,
        ),
        interval: poolInterval,
        builder: (rows) => _StandingsTable(
          rows,
          live: live == null ? null : {for (final s in live) s.row.team.id: s},
          competition: competition,
          favoriteId: favoriteId,
          accent: accent,
        ),
      ),
      AsyncValue(:final error?) => CenteredMessage(
        error is Exception
            ? 'Classement indisponible pour le moment.\n'
                  'Nouvel essai dans 1 minute.'
            : 'Un problème est survenu.\nRedémarrez le boîtier.',
      ),
      _ => Center(
        child: CircularProgressIndicator(color: BoxPalette.of(context).muted),
      ),
    };
  }
}

/// Montre les groupes l'un après l'autre, un toutes les [interval], avec
/// des points dessous. Un seul groupe : pas de rotation, pas de points.
class _PoolRotation extends StatefulWidget {
  const _PoolRotation({
    required this.groups,
    required this.interval,
    required this.builder,
  });

  final List<List<StandingRow>> groups;
  final Duration interval;
  final Widget Function(List<StandingRow> rows) builder;

  @override
  State<_PoolRotation> createState() => _PoolRotationState();
}

class _PoolRotationState extends State<_PoolRotation> {
  var _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (widget.groups.length > 1) {
        setState(() => _index = (_index + 1) % widget.groups.length);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.groups.length;
    // Moins de poules qu'avant (classement rechargé) : on reste dedans.
    final index = _index % count;
    final table = AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: KeyedSubtree(
        key: ValueKey(index),
        child: widget.builder(widget.groups[index]),
      ),
    );
    if (count == 1) return table;

    final muted = BoxPalette.of(context).muted;
    return Column(
      children: [
        Expanded(child: table),
        const SizedBox(height: 6),
        Row(
          key: const ValueKey('pool-dots'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == index ? muted : muted.withValues(alpha: 0.3),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Le tableau entier, sans défilement : en paysage, deux colonnes de 7 ; en
/// portrait, une seule colonne de 14. Chaque ligne est un `Expanded` : la
/// hauteur disponible est partagée en parts égales.
class _StandingsTable extends StatelessWidget {
  const _StandingsTable(
    this.rows, {
    required this.live,
    required this.competition,
    required this.favoriteId,
    required this.accent,
  });

  final List<StandingRow> rows;

  /// Le classement provisoire par id d'équipe, `null` hors direct.
  final Map<String, LiveStanding>? live;
  final Competition competition;
  final String favoriteId;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    // La saison vient des lignes : en août, c'est celle d'avant (repli), et
    // l'écran le dit au lieu de faire passer l'ancien classement pour neuf.
    final season = rows.first.season;
    final seasons = competition.crossesNewYear
        ? 'Saison ${season - 1}-${season % 100}'
        : 'Saison $season';
    final group = rows.first.group;
    // En direct, la saison ne dit rien d'utile : on dit plutôt que ce
    // classement n'est pas encore le vrai.
    final when = live == null ? seasons : 'Provisoire · en direct';
    final seasonLabel = group == null ? when : '$group · $when';

    Widget column(List<StandingRow> part, String title) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(title),
        for (final row in part)
          Expanded(
            // Un appui ouvre la fiche du club.
            child: TutorialAnchor(
              id: row == rows.first ? 'standings-row' : 'standings-row-other',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => openTeam(context, row.team, competition),
                child: StandingTile(
                  row,
                  live: live?[row.team.id],
                  highlightColor: row.team.id == favoriteId ? accent : null,
                  // Les zones ne valent que pour le Top 14 : les poules et les
                  // autres championnats ont leurs propres règles.
                  showZones: competition == top14,
                ),
              ),
            ),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Deux colonnes seulement pour un long classement : une poule de 6
        // tient mieux sur une seule.
        if (constraints.maxWidth < 700 || rows.length <= maxSingleColumnRows) {
          return column(rows, seasonLabel);
        }

        final half = (rows.length + 1) ~/ 2;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: column(rows.sublist(0, half), seasonLabel)),
            const SizedBox(width: 20),
            Expanded(child: column(rows.sublist(half), '')),
          ],
        );
      },
    );
  }
}

/// L'en-tête des colonnes, aligné sur les lignes.
class _Header extends StatelessWidget {
  const _Header(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 3, bottom: 4),
      child: _RowLayout(
        rank: '',
        trend: const SizedBox(),
        badge: const SizedBox(width: 24),
        team: title,
        played: 'J',
        difference: 'Diff',
        points: 'Pts',
        style: TextStyle(
          color: palette.muted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Une ligne du classement : « ▌1 [pastille] RC Toulon  10  +45  47 ».
class StandingTile extends StatelessWidget {
  const StandingTile(
    this.row, {
    super.key,
    this.live,
    this.highlightColor,
    this.showZones = true,
  });

  final StandingRow row;

  /// La ligne du classement provisoire, `null` hors direct.
  final LiveStanding? live;

  /// Ligne du favori : fond teinté à ses couleurs. `null` pour les autres.
  final Color? highlightColor;

  /// Barre de zone du Top 14 à gauche de la ligne.
  final bool showZones;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final difference = row.pointsDifference;
    final zone = showZones ? _zoneColor(row.rank) : null;
    final isFavorite = highlightColor != null;

    return Container(
      decoration: BoxDecoration(
        color: highlightColor?.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          // Barre de zone à gauche : qualifiés, barragiste, relégué. Une
          // vraie barre plutôt qu'une bordure : une bordure d'un seul côté
          // sur un coin arrondi dessine un contour sur toute la ligne.
          Container(
            key: ValueKey('zone-${row.team.id}'),
            width: 3,
            margin: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: zone,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: _RowLayout(
              rank: '${row.rank}',
              trend: _Trend(live?.rankChange ?? 0),
              badge: ClubBadge(row.team, size: 24),
              team: row.team.name,
              playing: live?.playing ?? false,
              played: '${row.played}',
              // Signe explicite : « +12 » se lit mieux que « 12 » à côté de
              // « -8 ».
              difference: difference > 0 ? '+$difference' : '$difference',
              points: '${row.points}',
              style: TextStyle(
                color: palette.foreground,
                fontSize: 15,
                fontWeight: isFavorite ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Zones du Top 14 : 1-2 en demi-finale, 3-6 en barrage, 13e en barrage
  /// d'accession, 14e relégué.
  static Color? _zoneColor(int rank) => switch (rank) {
    1 || 2 => AppColors.zoneSemiFinal,
    >= 3 && <= 6 => AppColors.zonePlayoff,
    13 => AppColors.zoneRelegationPlayoff,
    14 => AppColors.zoneRelegation,
    _ => null,
  };
}

/// Les colonnes, partagées par l'en-tête et les lignes : largeurs fixes et
/// chiffres tabulaires pour que tout reste aligné d'une ligne à l'autre.
class _RowLayout extends StatelessWidget {
  const _RowLayout({
    required this.rank,
    required this.trend,
    required this.badge,
    required this.team,
    required this.played,
    required this.difference,
    required this.points,
    required this.style,
    this.playing = false,
  });

  final String rank;

  /// La flèche des places gagnées ou perdues (en direct).
  final Widget trend;
  final Widget badge;
  final String team;
  final String played;
  final String difference;
  final String points;
  final TextStyle style;

  /// L'équipe joue en ce moment : un point rouge, et ses points en rouge.
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final numbers = style.copyWith(fontFeatures: tabularFigures);
    // Matchs joués et différence en retrait : l'œil va d'abord aux points.
    final secondary = numbers.copyWith(color: palette.muted);

    Widget cell(String text, double width, TextStyle style) => SizedBox(
      width: width,
      child: Text(text, textAlign: TextAlign.right, style: style),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          cell(rank, 22, secondary),
          SizedBox(width: 14, child: trend),
          badge,
          const SizedBox(width: 10),
          if (playing) ...[
            Container(
              key: const ValueKey('playing'),
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: palette.live,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(team, overflow: TextOverflow.ellipsis, style: style),
          ),
          cell(played, 26, secondary),
          cell(difference, 46, secondary),
          cell(
            points,
            38,
            numbers.copyWith(
              fontWeight: FontWeight.w800,
              color: playing ? palette.live : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// ▲ vert pour des places gagnées, ▼ rouge pour des places perdues, rien
/// sinon.
class _Trend extends StatelessWidget {
  const _Trend(this.change);

  final int change;

  @override
  Widget build(BuildContext context) {
    if (change == 0) return const SizedBox();
    final up = change > 0;
    return Icon(
      up ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
      key: ValueKey(up ? 'rank-up' : 'rank-down'),
      size: 20,
      color: up ? const Color(0xFF2E9E5B) : const Color(0xFFC8372D),
    );
  }
}
