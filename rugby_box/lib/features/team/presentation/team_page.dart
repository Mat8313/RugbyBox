import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/current_value.dart';
import '../../../core/domain/competition.dart';
import '../../../core/domain/standing_row.dart';
import '../../../core/domain/team.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/box_palette.dart';
import '../../../core/ui/centered_message.dart';
import '../../../core/ui/club_badge.dart';
import '../../../core/ui/page_parts.dart';
import '../../fixtures/presentation/matches_screen.dart';
import '../../match/presentation/match_page.dart';
import '../../standings/domain/standings_pages.dart';
import '../../standings/presentation/standings_notifier.dart';
import '../../tutorial/domain/tutorial_script.dart';
import '../../tutorial/presentation/tutorial_anchor.dart';
import '../../tutorial/presentation/tutorial_notifier.dart';
import 'team_providers.dart';

/// Ouvre la fiche de [team] dans [competition] par-dessus l'écran courant.
void openTeam(BuildContext context, Team team, Competition competition) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: TutorialPages.team),
        builder: (_) => TeamPage(team: team, competition: competition),
      ),
    );

/// La fiche d'une équipe : son rang en tête, puis trois onglets, sa saison
/// (stats et coin du classement), sa forme et ses prochains matchs.
///
/// ESPN n'a ni effectif ni calendrier par équipe : la fiche assemble le
/// classement, les matchs déjà chargés et le résumé de son prochain match.
class TeamPage extends ConsumerStatefulWidget {
  const TeamPage({super.key, required this.team, required this.competition});

  final Team team;

  /// La compétition dont on montre le classement.
  final Competition competition;

  @override
  ConsumerState<TeamPage> createState() => _TeamPageState();
}

class _TeamPageState extends ConsumerState<TeamPage> {
  /// `null` tant que personne n'a touché aux onglets.
  _TeamTab? _tab;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final standings = ref.watch(standingsProvider(widget.competition)).current;
    final rows = standings.value;
    final row = rows?.where((r) => r.team.id == widget.team.id).firstOrNull;
    // Pas au classement (Challenge Cup sans classement chez ESPN) : la
    // Saison serait vide, on ouvre sur la Forme.
    final tab =
        _tab ?? (rows != null && row == null ? _TeamTab.form : _TeamTab.season);

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                team: widget.team,
                competition: widget.competition,
                row: row,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final choice in _TeamTab.values)
                    Expanded(
                      child: TutorialAnchor(
                        id: 'team-tab-${choice.name}',
                        child: PageTab(
                          key: ValueKey('tab-${choice.name}'),
                          label: choice.label,
                          selected: choice == tab,
                          onTap: () {
                            setState(() => _tab = choice);
                            reportTutorial(
                              context,
                              TutorialAction.teamTab,
                              choice.name,
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: switch (tab) {
                  _TeamTab.season => switch (standings) {
                    AsyncValue(hasValue: true) when row == null =>
                      const CenteredMessage(
                        'Cette équipe n’est pas au classement de cette '
                        'compétition.',
                      ),
                    AsyncValue(hasValue: true) => _SeasonTab(
                      row: row!,
                      neighbors: standingNeighbors(rows!, widget.team.id),
                    ),
                    AsyncValue(:final error?) => UnavailableMessage(
                      error,
                      'Classement',
                    ),
                    _ => const PageSpinner(),
                  },
                  _TeamTab.form => _FormTab(widget.team),
                  _TeamTab.matches => _MatchesTab(widget.team),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les onglets de la fiche, dans l'ordre affiché.
enum _TeamTab {
  season('Saison'),
  form('Forme'),
  matches('Prochains matchs');

  const _TeamTab(this.label);

  final String label;
}

/// « Retour », l'écusson, le nom, puis « 6e · Top 14 ».
class _Header extends StatelessWidget {
  const _Header({
    required this.team,
    required this.competition,
    required this.row,
  });

  final Team team;
  final Competition competition;
  final StandingRow? row;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final rank = switch (row) {
      null => null,
      StandingRow(rank: 1) => '1er',
      StandingRow(:final rank) => '${rank}e',
    };
    final group = row?.group;
    return Row(
      children: [
        TutorialAnchor(
          id: 'back',
          child: IconButton(
            tooltip: 'Retour',
            iconSize: 30,
            color: palette.foreground,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        const SizedBox(width: 4),
        ClubBadge(team, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                team.name,
                key: const ValueKey('team-name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                [?rank, competition.name, ?group].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.muted, fontSize: 14),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Un nombre décimal à la française, un chiffre après la virgule.
String _decimal(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

String _signed(int value) => value > 0 ? '+$value' : '$value';

/// L'onglet Saison : les tuiles de stats, puis le coin du classement. Côte
/// à côte en paysage ; empilés, avec défilement, en portrait.
class _SeasonTab extends StatelessWidget {
  const _SeasonTab({required this.row, required this.neighbors});

  final StandingRow row;
  final List<StandingRow> neighbors;

  @override
  Widget build(BuildContext context) {
    final (forAvg, againstAvg) = (
      row.averagePointsFor,
      row.averagePointsAgainst,
    );
    final tiles = <StatTile>[
      StatTile(
        label: 'Bilan',
        value: '${row.won}V ${row.drawn}N ${row.lost}D',
        detail: '${row.played} matchs · ${row.points} pts',
      ),
      StatTile(
        label: 'Points',
        value: '${row.pointsFor} – ${row.pointsAgainst}',
        detail: forAvg == null || againstAvg == null
            ? null
            : '${_decimal(forAvg)} – ${_decimal(againstAvg)} par match',
      ),
      if ((row.triesFor, row.triesAgainst) case (final tf?, final ta?))
        StatTile(label: 'Essais', value: '$tf – $ta', detail: _signed(tf - ta)),
      StatTile(
        label: 'Bonus',
        value: '${row.tryBonus + row.losingBonus}',
        detail: '${row.tryBonus} off. · ${row.losingBonus} déf.',
      ),
    ];
    final table = _Neighbors(rows: neighbors, teamId: row.team.id);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > constraints.maxHeight) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 3, child: _TileGrid(tiles)),
              const SizedBox(width: 14),
              Expanded(flex: 2, child: table),
            ],
          );
        }
        return ListView(
          children: [
            for (var i = 0; i < tiles.length; i += 2) ...[
              SizedBox(
                height: 96,
                child: _TileLine(
                  tiles.sublist(i, (i + 2).clamp(0, tiles.length)),
                ),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(height: 300, child: table),
          ],
        );
      },
    );
  }
}

/// Les tuiles deux par deux, sur toute la hauteur.
class _TileGrid extends StatelessWidget {
  const _TileGrid(this.tiles);

  final List<StatTile> tiles;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 10),
          Expanded(
            child: _TileLine(tiles.sublist(i, (i + 2).clamp(0, tiles.length))),
          ),
        ],
      ],
    );
  }
}

/// Une ligne de tuiles de même largeur ; une tuile seule garde sa moitié.
class _TileLine extends StatelessWidget {
  const _TileLine(this.tiles);

  final List<StatTile> tiles;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: tiles[0]),
        const SizedBox(width: 10),
        Expanded(child: tiles.length > 1 ? tiles[1] : const SizedBox()),
      ],
    );
  }
}

/// Une tuile de stat : étiquette, valeur en grand, détail facultatif.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.detail,
  });

  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: palette.tile,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label.toUpperCase(),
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
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    fontFeatures: tabularFigures,
                  ),
                ),
              ),
              if (detail case final detail?)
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

/// Le coin du classement : rang, écusson, nom et points ; la ligne de
/// l'équipe mise en avant.
class _Neighbors extends StatelessWidget {
  const _Neighbors({required this.rows, required this.teamId});

  final List<StandingRow> rows;
  final String teamId;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Au classement'),
        for (final row in rows)
          Expanded(
            child: Container(
              key: ValueKey('neighbor-${row.team.id}'),
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: row.team.id == teamId
                    ? accent.withValues(alpha: 0.2)
                    : palette.tile.withValues(alpha: palette.tile.a * 0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 26,
                    child: Text(
                      '${row.rank}',
                      style: TextStyle(color: palette.muted, fontSize: 14),
                    ),
                  ),
                  ClubBadge(row.team, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      row.team.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 14,
                        fontWeight: row.team.id == teamId
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    '${row.points}',
                    style: TextStyle(
                      color: palette.foreground,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// L'onglet Forme : ses derniers matchs, du plus récent au plus ancien.
class _FormTab extends ConsumerWidget {
  const _FormTab(this.team);

  final Team team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(teamFormProvider(team.id))) {
      AsyncValue(hasValue: true, value: null) => const CenteredMessage(
        'Pas de match dans les 14 prochains jours : ESPN ne donne la forme '
        'qu’autour d’un match.',
      ),
      AsyncValue(hasValue: true, :final value?) when value.isEmpty =>
        const CenteredMessage('Pas de match récent.'),
      AsyncValue(hasValue: true, :final value?) => ListView(
        children: [for (final game in value) FormGameRow(game: game)],
      ),
      AsyncValue(:final error?) => UnavailableMessage(error, 'Forme'),
      _ => const PageSpinner(),
    };
  }
}

/// L'onglet Prochains matchs : une carte par match, un appui l'ouvre.
class _MatchesTab extends ConsumerWidget {
  const _MatchesTab(this.team);

  final Team team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(teamNextMatchesProvider(team.id))) {
      AsyncValue(hasValue: true, :final value?) when value.isEmpty =>
        const CenteredMessage('Pas de match dans les 14 prochains jours.'),
      AsyncValue(hasValue: true, :final value?) => LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          return ListView.separated(
            itemCount: value.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => SizedBox(
              height: compact ? 96 : 64,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => openMatch(context, value[i]),
                child: MatchTile(
                  value[i],
                  compact: compact,
                  showDay: true,
                  showCompetition: true,
                ),
              ),
            ),
          );
        },
      ),
      AsyncValue(:final error?) => UnavailableMessage(error, 'Matchs'),
      _ => const PageSpinner(),
    };
  }
}
