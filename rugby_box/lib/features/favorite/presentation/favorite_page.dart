import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/competitions.dart';
import '../../../core/domain/match.dart';
import '../../../core/domain/standing_row.dart';
import '../../../core/domain/team.dart';
import '../../../core/time/clock_sync.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/box_palette.dart';
import '../../../core/ui/club_badge.dart';
import '../../../core/ui/club_colors.dart';
import '../../../core/ui/match_labels.dart';
import '../../match/presentation/match_page.dart';
import 'favorite_providers.dart';

/// La page « Match du favori » : le score en très grand (style Keynote),
/// et des tuiles d'infos en dessous (style Bento).
///
/// Quand le favori joue en direct, la page passe sur fond noir avec une
/// lueur à ses couleurs.
class FavoritePage extends ConsumerWidget {
  const FavoritePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncMatch = ref.watch(favoriteMatchProvider);
    final asyncStanding = ref.watch(favoriteStandingProvider);
    final teamId = ref.watch(favoriteTeamIdProvider);
    final next = ref.watch(nextFavoriteMatchProvider);

    final match = asyncMatch.value;
    final standing = asyncStanding.value;
    // Le favori lui-même : dans son match s'il joue, sinon au classement.
    final Team? favorite = match == null
        ? standing?.team
        : (match.homeTeam.id == teamId ? match.homeTeam : match.awayTeam);

    final isLive = match?.status == MatchStatus.inProgress;
    final palette = isLive && favorite != null
        ? BoxPalette.fire(clubGlow(favorite.shortName))
        : BoxPalette.of(context);
    final theme = Theme.of(context);

    // Un appui ouvre le match du jour, sinon le prochain (compositions).
    final tapped = match ?? next;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tapped == null ? null : () => openMatch(context, tapped),
      child: AnimatedTheme(
        duration: const Duration(milliseconds: 700),
        data: theme.copyWith(
          brightness: palette.glow != null ? Brightness.dark : theme.brightness,
          extensions: [palette],
        ),
        child: _Backdrop(
          // Sans les matchs (chargement ou panne), on ne sait pas si le favori
          // joue : afficher « pas de match » serait un mensonge.
          child: favorite == null || !asyncMatch.hasValue
              ? _Placeholder(
                  asyncMatch: asyncMatch,
                  asyncStanding: asyncStanding,
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final tiles = _tilesFor(standing);
                    return constraints.maxWidth > constraints.maxHeight
                        ? _LandscapeLayout(
                            favorite: favorite,
                            match: match,
                            next: next,
                            tiles: tiles.take(3).toList(),
                          )
                        : _PortraitLayout(
                            favorite: favorite,
                            match: match,
                            next: next,
                            tiles: tiles,
                          );
                  },
                ),
        ),
      ),
    );
  }
}

/// Le fond : uni, ou noir avec une lueur qui monte du bas en mode direct.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final glow = palette.glow;

    // En portrait, la lueur monte plus haut : elle couvre tout l'écran au
    // lieu de rester sous les tuiles.
    final isPortrait = MediaQuery.sizeOf(context).aspectRatio < 1;

    // Le fond uni SOUS la lueur : dans une `BoxDecoration`, `color` est
    // ignoré dès qu'il y a un `gradient`.
    return ColoredBox(
      color: palette.background,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: glow == null
              ? null
              : RadialGradient(
                  center: const Alignment(0, 1.35),
                  radius: isPortrait ? 1.75 : 1.25,
                  colors: [
                    glow,
                    Color.lerp(
                      glow,
                      const Color(0xFF000000),
                      0.62,
                    )!.withValues(alpha: glow.a),
                    glow.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.45, 0.85],
                ),
        ),
        child: SizedBox.expand(child: child),
      ),
    );
  }
}

/// Paysage : en-tête, les deux équipes de part et d'autre du score, puis
/// trois tuiles.
class _LandscapeLayout extends StatelessWidget {
  const _LandscapeLayout({
    required this.favorite,
    required this.match,
    required this.next,
    required this.tiles,
  });

  final Team favorite;
  final Match? match;

  /// Le prochain match, annoncé quand [match] est `null`.
  final Match? next;
  final List<_TileData> tiles;

  @override
  Widget build(BuildContext context) {
    final match = this.match;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(match),
          Expanded(
            child: match == null
                ? _NoMatch(favorite, next: next)
                : Row(
                    children: [
                      Expanded(flex: 2, child: _TeamColumn(match.homeTeam)),
                      Expanded(flex: 5, child: _BigScore(match)),
                      Expanded(flex: 2, child: _TeamColumn(match.awayTeam)),
                    ],
                  ),
          ),
          SizedBox(height: 96, child: _TileRow(tiles)),
        ],
      ),
    );
  }
}

/// Portrait : une ligne par équipe (pastille, nom, score), puis quatre
/// tuiles en 2 × 2. Tout l'écran est utilisé, sans défilement.
class _PortraitLayout extends StatelessWidget {
  const _PortraitLayout({
    required this.favorite,
    required this.match,
    required this.next,
    required this.tiles,
  });

  final Team favorite;
  final Match? match;

  /// Le prochain match, annoncé quand [match] est `null`.
  final Match? next;
  final List<_TileData> tiles;

  @override
  Widget build(BuildContext context) {
    final match = this.match;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(match),
          Expanded(
            // Écran plus petit que prévu (autre `--pixel-ratio`) : le bloc
            // rapetisse au lieu de déborder sur l'en-tête et les tuiles.
            child: match == null
                ? _NoMatch(favorite, next: next)
                : LayoutBuilder(
                    builder: (context, constraints) => FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _TeamLine(match, home: true),
                            const SizedBox(height: 4),
                            _TeamLine(match, home: false),
                            if (!match.status.hasScore) ...[
                              const SizedBox(height: 28),
                              SizedBox(height: 170, child: _BigScore(match)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
          SizedBox(height: 112, child: _TileRow(tiles.sublist(0, 2))),
          const SizedBox(height: 12),
          SizedBox(height: 112, child: _TileRow(tiles.sublist(2, 4))),
        ],
      ),
    );
  }
}

/// « TOP 14 » à gauche, l'état du match à droite.
class _Header extends StatelessWidget {
  const _Header(this.match);

  final Match? match;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final match = this.match;
    final isLive = match?.status == MatchStatus.inProgress;

    return Row(
      children: [
        Text(
          (match?.competition.name ?? 'Top 14').toUpperCase(),
          style: TextStyle(
            color: palette.muted,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
          ),
        ),
        const Spacer(),
        if (isLive) ...[
          _PulsingDot(color: palette.live),
          const SizedBox(width: 8),
        ],
        // Écran étroit : « PAS DE MATCH AUJOURD’HUI » rapetisse au lieu de
        // déborder.
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              _statusLabel(match).toUpperCase(),
              style: TextStyle(
                color: isLive ? palette.live : palette.muted,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _statusLabel(Match? match) => switch (match?.status) {
    null => 'Pas de match aujourd’hui',
    MatchStatus.planned => 'Aujourd’hui',
    _ => matchStatusLabel(match!),
  };
}

/// Le score « 28 – 10 », ou l'heure du coup d'envoi avant le match.
///
/// `FittedBox` : le texte se réduit s'il manque de place (« 104 – 3 »), au
/// lieu de déborder.
class _BigScore extends StatelessWidget {
  const _BigScore(this.match);

  final Match match;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final style = TextStyle(
      color: palette.foreground,
      fontSize: 170,
      fontWeight: FontWeight.w200,
      letterSpacing: -6,
      height: 1,
      fontFeatures: tabularFigures,
    );

    final Widget text = match.status.hasScore
        ? Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${match.homeScore ?? 0}'),
                TextSpan(
                  text: ' – ',
                  style: TextStyle(
                    color: palette.foreground.withValues(alpha: 0.22),
                  ),
                ),
                TextSpan(text: '${match.awayScore ?? 0}'),
              ],
            ),
            style: style,
          )
        : Text(kickoffLabel(match), style: style);

    return Center(
      child: FittedBox(fit: BoxFit.scaleDown, child: text),
    );
  }
}

/// Paysage : pastille et nom complet, l'un sous l'autre.
class _TeamColumn extends StatelessWidget {
  const _TeamColumn(this.team);

  final Team team;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ClubBadge(team, size: 64),
        const SizedBox(height: 12),
        Text(
          team.name.toUpperCase(),
          textAlign: TextAlign.center,
          maxLines: 2,
          style: TextStyle(
            color: palette.foreground,
            fontSize: 12,
            fontWeight: FontWeight.w500,
            letterSpacing: 2.2,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}

/// Portrait : pastille, nom complet, et score à droite.
///
/// Les deux scores ont la même couleur : un score pâli, en grand et sur la
/// lueur du direct, se lisait comme un filigrane.
class _TeamLine extends StatelessWidget {
  const _TeamLine(this.match, {required this.home});

  final Match match;
  final bool home;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => _build(context, constraints.maxWidth),
    );
  }

  Widget _build(BuildContext context, double maxWidth) {
    final palette = BoxPalette.of(context);
    final team = home ? match.homeTeam : match.awayTeam;
    final score = home ? match.homeScore : match.awayScore;

    return Row(
      children: [
        ClubBadge(team, size: 60),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            team.name.toUpperCase(),
            maxLines: 2,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 15,
              fontWeight: FontWeight.w500,
              letterSpacing: 2,
              height: 1.3,
            ),
          ),
        ),
        // Largeur plafonnée à la moitié de la ligne : un score à 3 chiffres,
        // ou un écran plus étroit, réduit le score au lieu d'écraser le nom
        // jusqu'à le faire disparaître.
        if (match.status.hasScore)
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth / 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${score ?? 0}',
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 190,
                  fontWeight: FontWeight.w200,
                  letterSpacing: -6,
                  height: 1,
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Le favori ne joue pas aujourd'hui : sa pastille, en grand, et son
/// prochain match s'il est connu.
///
/// `FittedBox` : sur un écran plus petit que prévu, le bloc rapetisse au
/// lieu de déborder sur l'en-tête et les tuiles.
class _NoMatch extends StatelessWidget {
  const _NoMatch(this.favorite, {required this.next});

  final Team favorite;
  final Match? next;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final next = this.next;

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClubBadge(favorite, size: 96),
          const SizedBox(height: 18),
          Text(
            favorite.name.toUpperCase(),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 18,
              fontWeight: FontWeight.w500,
              letterSpacing: 3,
            ),
          ),
          if (next != null) _NextMatch(next, favoriteId: favorite.id),
        ],
      ),
    );
  }
}

/// « Prochain match », sa date et son adversaire.
class _NextMatch extends ConsumerWidget {
  const _NextMatch(this.match, {required this.favoriteId});

  final Match match;
  final String favoriteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BoxPalette.of(context);
    final nowUtc = ref.watch(clockProvider)();
    final atHome = match.homeTeam.id == favoriteId;
    final opponent = atHome ? match.awayTeam : match.homeTeam;

    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        children: [
          Text(
            'PROCHAIN MATCH',
            style: TextStyle(
              color: palette.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${longDayLabel(match.kickoffUtc, nowUtc)} · ${kickoffLabel(match)}',
            style: TextStyle(
              color: palette.foreground,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            [
              atHome ? 'contre ${opponent.name}' : 'à ${opponent.name}',
              // Les tuiles parlent du Top 14 : un match de coupe le dit.
              if (match.competition != top14) match.competition.name,
            ].join(' · '),
            style: TextStyle(color: palette.muted, fontSize: 15),
          ),
        ],
      ),
    );
  }
}

/// Une tuile : étiquette, valeur, et un détail facultatif.
typedef _TileData = ({String label, String value, String? detail});

/// Les tuiles, tirées du classement du favori. Les trois premières vont en
/// paysage, les quatre en portrait.
List<_TileData> _tilesFor(StandingRow? row) {
  if (row == null) {
    return [
      for (final label in ['Classement', 'Bilan', 'Différence', 'Bonus'])
        (label: label, value: '–', detail: null),
    ];
  }
  final diff = row.pointsDifference;
  return [
    (
      label: 'Classement',
      value: row.rank == 1 ? '1er' : '${row.rank}e',
      detail: '${row.points} pts',
    ),
    (
      label: 'Bilan',
      value: '${row.won}V ${row.drawn}N ${row.lost}D',
      detail: '${row.played} matchs',
    ),
    (
      label: 'Différence',
      value: diff > 0 ? '+$diff' : '$diff',
      detail: '${row.pointsFor} pour · ${row.pointsAgainst} contre',
    ),
    (
      label: 'Bonus',
      value: '${row.tryBonus + row.losingBonus}',
      detail: '${row.tryBonus} off. · ${row.losingBonus} déf.',
    ),
  ];
}

/// Des tuiles côte à côte, de même largeur.
class _TileRow extends StatelessWidget {
  const _TileRow(this.tiles);

  final List<_TileData> tiles;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, tile) in tiles.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: _Tile(tile)),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.data);

  final _TileData data;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: palette.tile,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            data.label.toUpperCase(),
            style: TextStyle(
              color: palette.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  fontFeatures: tabularFigures,
                ),
              ),
              if (data.detail case final detail?)
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pas encore de favori à montrer : chargement, panne, ou équipe introuvable.
class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.asyncMatch, required this.asyncStanding});

  final AsyncValue<Match?> asyncMatch;
  final AsyncValue<StandingRow?> asyncStanding;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final error = asyncMatch.error ?? asyncStanding.error;

    final String? message = switch (error) {
      Exception() =>
        'Données indisponibles pour le moment.\nNouvel essai dans 1 minute.',
      Object() => 'Un problème est survenu.\nRedémarrez le boîtier.',
      null when asyncMatch.hasValue && asyncStanding.hasValue =>
        'Équipe favorite introuvable.',
      null => null,
    };

    return Center(
      child: message == null
          ? CircularProgressIndicator(color: palette.muted)
          : Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, fontSize: 16),
            ),
    );
  }
}

/// Le point « en direct », qui bat doucement.
class _PulsingDot extends StatefulWidget {
  const _PulsingDot({required this.color});

  final Color color;

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    lowerBound: 0.25,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}
