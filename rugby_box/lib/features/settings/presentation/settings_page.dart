import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/carousel_pages.dart';
import '../../../core/data/competitions.dart';
import '../../../core/data/espn/espn_team_names.dart';
import '../../../core/domain/competition.dart';
import '../../../core/domain/team.dart';
import '../../../core/ui/box_palette.dart';
import '../../../core/ui/club_badge.dart';
import '../../../core/ui/club_colors.dart';
import '../../tutorial/domain/tutorial_script.dart';
import '../../tutorial/presentation/tutorial_anchor.dart';
import '../../tutorial/presentation/tutorial_notifier.dart';
import '../domain/carousel_settings.dart';
import '../domain/settings.dart';
import 'settings_notifier.dart';

/// Ouvre la page des réglages par-dessus l'écran d'accueil.
Future<void> openSettings(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    settings: const RouteSettings(name: TutorialPages.settings),
    builder: (_) => const SettingsPage(),
  ),
);

/// Les clubs proposés comme favori, dans l'ordre alphabétique de leur nom.
final List<Team> _clubs = [
  for (final MapEntry(key: id, value: labels) in espnTeamNames.entries)
    Team(id: id, name: labels.name, shortName: labels.shortName),
]..sort((a, b) => a.name.compareTo(b.name));

/// Les réglages : équipe favorite, sens de la box, compétitions suivies.
///
/// Tout tient sur un écran, sans défilement, dans les deux sens : 7 clubs
/// par ligne en paysage, 4 en portrait. Chaque choix s'applique et
/// s'enregistre tout de suite : pas de bouton « Valider » à oublier.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BoxPalette.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 10, 14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isLandscape = constraints.maxWidth > constraints.maxHeight;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Réglages',
                          style: TextStyle(
                            color: palette.foreground,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        key: const ValueKey('tutorial-replay'),
                        style: TextButton.styleFrom(
                          foregroundColor: palette.muted,
                          textStyle: const TextStyle(fontSize: 15),
                        ),
                        onPressed: () {
                          Navigator.of(context)
                              .popUntil((route) => route.isFirst);
                          ref.read(tutorialProvider.notifier).start();
                        },
                        icon: const Icon(Icons.school_rounded),
                        label: const Text('Revoir la visite'),
                      ),
                      TutorialAnchor(
                        id: 'back',
                        child: IconButton(
                          tooltip: 'Fermer',
                          iconSize: 30,
                          color: palette.foreground,
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    ],
                  ),
                  _SectionTitle('Équipe favorite', palette: palette),
                  Expanded(
                    child: ClubGrid(
                      columns: isLandscape ? 7 : 4,
                      selectedId: settings.favoriteTeamId,
                      onSelected: notifier.setFavoriteTeam,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SectionTitle('Sens de la box', palette: palette),
                  OrientationChoice(
                    value: settings.orientation,
                    onChanged: notifier.setOrientation,
                  ),
                  const SizedBox(height: 6),
                  ..._bottomButtons(
                    context,
                    isLandscape: isLandscape,
                    competitions: settings.followedCompetitionIds.length,
                    onReset: notifier.factoryReset,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {required this.palette});

  final String text;
  final BoxPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: palette.muted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

/// La grille des clubs : les lignes se partagent la hauteur disponible,
/// chaque case garde la même taille.
class ClubGrid extends StatelessWidget {
  const ClubGrid({
    super.key,
    required this.columns,
    required this.selectedId,
    required this.onSelected,
  });

  final int columns;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final rows = (_clubs.length / columns).ceil();
    return Column(
      children: [
        for (var row = 0; row < rows; row++)
          Expanded(
            child: Row(
              children: [
                for (var column = 0; column < columns; column++)
                  Expanded(
                    child: row * columns + column < _clubs.length
                        ? ClubChoice(
                            team: _clubs[row * columns + column],
                            selected:
                                _clubs[row * columns + column].id == selectedId,
                            onTap: () =>
                                onSelected(_clubs[row * columns + column].id),
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Une case de la grille : la pastille du club et son nom. Le club choisi
/// est cerclé de sa couleur.
class ClubChoice extends StatelessWidget {
  const ClubChoice({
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

    return Padding(
      padding: const EdgeInsets.all(3),
      child: Material(
        color: selected ? accent.withValues(alpha: 0.18) : palette.tile,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? accent : Colors.transparent,
            width: 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final badge = (constraints.maxHeight * 0.5).clamp(18.0, 56.0);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClubBadge(team, size: badge),
                    const SizedBox(height: 4),
                    Text(
                      team.name,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 11,
                        height: 1.1,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Deux gros boutons : Paysage / Portrait.
class OrientationChoice extends StatelessWidget {
  const OrientationChoice({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ScreenOrientation value;
  final ValueChanged<ScreenOrientation> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return Row(
      children: [
        for (final (orientation, label, icon) in const [
          (
            ScreenOrientation.landscape,
            'Paysage',
            Icons.stay_current_landscape_rounded,
          ),
          (
            ScreenOrientation.portrait,
            'Portrait',
            Icons.stay_current_portrait_rounded,
          ),
        ])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Material(
                color: orientation == value
                    ? Theme.of(context).colorScheme.primary
                    : palette.tile,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onChanged(orientation),
                  child: SizedBox(
                    height: 48,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icon,
                          color: orientation == value
                              ? Colors.white
                              : palette.foreground,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          label,
                          style: TextStyle(
                            color: orientation == value
                                ? Colors.white
                                : palette.foreground,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Les boutons du bas : les deux sous-pages et la remise à zéro. Une seule
/// ligne en paysage ; deux en portrait, où la largeur manque et la hauteur
/// ne manque pas.
List<Widget> _bottomButtons(
  BuildContext context, {
  required bool isLandscape,
  required int competitions,
  required Future<void> Function() onReset,
}) {
  void open(Widget page, String name) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: RouteSettings(name: name),
      builder: (_) => page,
    ),
  );

  final competitionsButton = Expanded(
    child: TutorialAnchor(
      id: 'settings-competitions',
      child: _WideButton(
        label: 'Compétitions suivies · $competitions',
        icon: Icons.chevron_right_rounded,
        onTap: () => open(const CompetitionsPage(), TutorialPages.competitions),
      ),
    ),
  );
  final carouselButton = Expanded(
    child: TutorialAnchor(
      id: 'settings-carousel',
      child: _WideButton(
        label: 'Carrousel',
        icon: Icons.chevron_right_rounded,
        onTap: () => open(const CarouselSettingsPage(), TutorialPages.carousel),
      ),
    ),
  );
  final reset = TutorialAnchor(
    id: 'settings-reset',
    child: _ResetButton(onConfirmed: onReset),
  );

  if (isLandscape) {
    return [
      Row(children: [competitionsButton, carouselButton, reset]),
    ];
  }
  return [
    Row(children: [competitionsButton]),
    Row(children: [carouselButton, reset]),
  ];
}

/// Un bouton de toute la largeur, au style des choix de la page.
class _WideButton extends StatelessWidget {
  const _WideButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Material(
        color: palette.tile,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: palette.foreground,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(icon, color: palette.muted),
                const SizedBox(width: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// « Remise à zéro » : discret (texte en sourdine, en bout de ligne) et
/// toujours confirmé, car il efface tout, Wi-Fi compris.
///
/// Confirmé, il ferme les réglages : l'écran d'accueil passe aussitôt au
/// parcours du premier démarrage (réglages remis à zéro), pendant que la
/// box oublie son Wi-Fi.
class _ResetButton extends StatelessWidget {
  const _ResetButton({required this.onConfirmed});

  final Future<void> Function() onConfirmed;

  Future<void> _confirm(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => const _ResetDialog(),
    );
    if (confirmed != true || !context.mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    await onConfirmed();
  }

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Material(
        color: palette.tile,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _confirm(context),
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(Icons.restart_alt_rounded, color: palette.muted),
                  const SizedBox(width: 6),
                  Text(
                    'Remise à zéro',
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// « Tout effacer ? » : dit ce qui sera perdu, et ce qu'il faudra refaire.
class _ResetDialog extends StatelessWidget {
  const _ResetDialog();

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final danger = Theme.of(context).colorScheme.error;
    return AlertDialog(
      backgroundColor: palette.tile,
      title: Text(
        'Remettre la box à zéro ?',
        style: TextStyle(
          color: palette.foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        // « Wi‑Fi » : trait d'union insécable, jamais coupé en fin de ligne.
        'Les réglages sont effacés et la box oublie son Wi‑Fi. '
        'Le premier démarrage recommence : il faudra la reconnecter '
        'avec le QR code.',
        style: TextStyle(color: palette.foreground, height: 1.3),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('Annuler', style: TextStyle(color: palette.foreground)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: danger),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Tout effacer'),
        ),
      ],
    );
  }
}

/// Le choix des compétitions suivies : une case par compétition du
/// catalogue, cochée ou non. Comme la page des réglages, tout tient sans
/// défilement (2 colonnes en paysage, 1 en portrait) et chaque appui
/// s'applique tout de suite. La dernière compétition suivie ne peut pas
/// être retirée (`SettingsNotifier`).
class CompetitionsPage extends ConsumerWidget {
  const CompetitionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BoxPalette.of(context);

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 18, 14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth > constraints.maxHeight
                  ? 2
                  : 1;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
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
                      Expanded(
                        child: Text(
                          'Compétitions suivies',
                          style: TextStyle(
                            color: palette.foreground,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
                    child: Text(
                      'Leurs matchs s’affichent, et leur classement quand '
                      'elles jouent.',
                      style: TextStyle(color: palette.muted, fontSize: 13),
                    ),
                  ),
                  Expanded(child: CompetitionGrid(columns: columns)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Une case par compétition du catalogue, cochée ou non, sur [columns]
/// colonnes : les lignes se partagent la hauteur disponible. Chaque appui
/// s'applique et s'enregistre tout de suite.
class CompetitionGrid extends ConsumerWidget {
  const CompetitionGrid({super.key, required this.columns});

  final int columns;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final followed = ref.watch(
      settingsProvider.select((s) => s.followedCompetitionIds),
    );
    final notifier = ref.read(settingsProvider.notifier);
    final rows = (allCompetitions.length / columns).ceil();
    return Column(
      children: [
        for (var row = 0; row < rows; row++)
          Expanded(
            child: Row(
              children: [
                for (var column = 0; column < columns; column++)
                  Expanded(
                    child: switch (row * columns + column) {
                      final i when i < allCompetitions.length =>
                        CompetitionChoice(
                          competition: allCompetitions[i],
                          followed: followed.contains(allCompetitions[i].id),
                          onTap: () => notifier.setCompetitionFollowed(
                            allCompetitions[i].id,
                            followed: !followed.contains(allCompetitions[i].id),
                          ),
                        ),
                      _ => const SizedBox.shrink(),
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Une case : le nom de la compétition et une coche.
class CompetitionChoice extends StatelessWidget {
  const CompetitionChoice({
    super.key,
    required this.competition,
    required this.followed,
    required this.onTap,
  });

  final Competition competition;
  final bool followed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final primary = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.all(3),
      child: Material(
        color: followed ? primary.withValues(alpha: 0.16) : palette.tile,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: followed ? primary : Colors.transparent,
            width: 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Row(
            children: [
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  competition.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 16,
                    fontWeight: followed ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              Icon(
                followed
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: followed ? primary : palette.muted,
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les réglages du carrousel : pour l'instant, la page qu'il garde à
/// l'écran pendant un match en direct. Trois choix côte à côte en paysage,
/// empilés en portrait ; un appui s'applique tout de suite.
class CarouselSettingsPage extends ConsumerWidget {
  const CarouselSettingsPage({super.key});

  static const _choices = [
    (
      LiveLock.favoriteFirst,
      'Mon équipe d’abord',
      'Sa page si elle joue, sinon le Multiplex, le Direct ou les matchs '
          'du jour.',
      Icons.shield_rounded,
    ),
    (
      LiveLock.matches,
      'Les matchs',
      'Le Multiplex, le Direct ou les matchs du jour, même si mon équipe '
          'joue.',
      Icons.view_agenda_rounded,
    ),
    (
      LiveLock.off,
      'Ne rien garder',
      'Les pages continuent de défiler pendant les matchs.',
      Icons.autorenew_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BoxPalette.of(context);
    final lock = ref.watch(settingsProvider.select((s) => s.liveLock));
    final carousel = ref.watch(settingsProvider.select((s) => s.carousel));
    final all = ref.watch(allCarouselPagesProvider);
    final notifier = ref.read(settingsProvider.notifier);
    // Toutes les pages possibles, dans l'ordre choisi, masquées comprises.
    final pages = arrangeCarousel(all, carousel.copyWith(hidden: const {}));

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 18, 0),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isLandscape = constraints.maxWidth > constraints.maxHeight;
              final tiles = [
                for (final (value, title, detail, icon) in _choices)
                  Padding(
                    padding: const EdgeInsets.all(3),
                    child: LiveLockChoice(
                      title: title,
                      detail: detail,
                      icon: icon,
                      selected: value == lock,
                      onTap: () => notifier.setLiveLock(value),
                    ),
                  ),
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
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
                      Expanded(
                        child: Text(
                          'Carrousel',
                          style: TextStyle(
                            color: palette.foreground,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    // Une dizaine de lignes : tout construit d'un coup.
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _SectionTitle('Pages', palette: palette),
                          for (final (i, id) in pages.indexed)
                            CarouselPageRow(
                              id: id,
                              label: _pageLabel(id),
                              visible: !carousel.hidden.contains(id),
                              canHide: carousel.canHide(all, id),
                              isHome: carousel.home == id,
                              isFirst: i == 0,
                              isLast: i == pages.length - 1,
                              onVisible: (visible) => notifier.setCarousel(
                                carousel.withVisible(all, id, visible: visible),
                              ),
                              onMove: (delta) => notifier.setCarousel(
                                carousel.moved(all, id, delta),
                              ),
                              onHome: () => notifier.setCarousel(
                                carousel.copyWith(home: id),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 6, 0, 16),
                            child: Text(
                              '★ : la page du démarrage. Le Multiplex ne paraît '
                              'que pendant les matchs ; un classement, quand sa '
                              'compétition joue bientôt.',
                              style: TextStyle(
                                color: palette.muted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          _SectionTitle('Durée par page', palette: palette),
                          TutorialAnchor(
                            id: 'carousel-interval',
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final seconds in carouselIntervalChoices)
                                  _IntervalChip(
                                    key: ValueKey('interval-$seconds'),
                                    label: switch (seconds) {
                                      0 => 'Arrêt',
                                      60 => '1 min',
                                      _ => '$seconds s',
                                    },
                                    selected:
                                        carousel.intervalSeconds == seconds,
                                    onTap: () => notifier.setCarousel(
                                      carousel.copyWith(
                                        intervalSeconds: seconds,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 0, 16),
                            child: Text(
                              'À l’arrêt, la page d’accueil revient au bout de 30 '
                              'secondes sans toucher l’écran.',
                              style: TextStyle(
                                color: palette.muted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          _SectionTitle(
                            'Pendant un match en direct',
                            palette: palette,
                          ),
                          TutorialAnchor(
                            id: 'carousel-lock',
                            child: isLandscape
                                ? IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (final tile in tiles)
                                          Expanded(child: tile),
                                      ],
                                    ),
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: tiles,
                                  ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 0, 0),
                            child: Text(
                              'Les pages se font toujours glisser au doigt ; la '
                              'page gardée revient au bout de 30 secondes.',
                              style: TextStyle(
                                color: palette.muted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Le nom d'une page pour les réglages.
  static String _pageLabel(String id) => switch (id) {
    CarouselPageIds.favorite => 'Mon équipe',
    CarouselPageIds.multiplex => 'Multiplex',
    CarouselPageIds.live => 'Direct',
    CarouselPageIds.matches => 'Journée',
    _ => 'Classement · ${competitionById(id.split(':').last)?.name ?? id}',
  };
}

/// Une page dans les réglages du carrousel : monter, descendre, le nom,
/// l'étoile de la page d'accueil et l'interrupteur affichée / masquée.
class CarouselPageRow extends StatelessWidget {
  const CarouselPageRow({
    super.key,
    required this.id,
    required this.label,
    required this.visible,
    required this.canHide,
    required this.isHome,
    required this.isFirst,
    required this.isLast,
    required this.onVisible,
    required this.onMove,
    required this.onHome,
  });

  final String id;
  final String label;
  final bool visible;

  /// Faux pour la dernière page affichée : son interrupteur est grisé.
  final bool canHide;
  final bool isHome;
  final bool isFirst;
  final bool isLast;
  final ValueChanged<bool> onVisible;
  final ValueChanged<int> onMove;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final accent = Theme.of(context).colorScheme.primary;

    return Container(
      height: 52,
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: palette.tile,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          IconButton(
            key: ValueKey('up-$id'),
            tooltip: 'Monter',
            color: palette.foreground,
            onPressed: isFirst ? null : () => onMove(-1),
            icon: const Icon(Icons.keyboard_arrow_up_rounded),
          ),
          TutorialAnchor(
            id: 'down-$id',
            child: IconButton(
              key: ValueKey('down-$id'),
              tooltip: 'Descendre',
              color: palette.foreground,
              onPressed: isLast ? null : () => onMove(1),
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: visible ? palette.foreground : palette.muted,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TutorialAnchor(
            id: 'home-$id',
            child: IconButton(
              key: ValueKey('home-$id'),
              tooltip: 'Page d’accueil',
              color: isHome ? accent : palette.muted,
              onPressed: onHome,
              icon: Icon(
                isHome ? Icons.star_rounded : Icons.star_outline_rounded,
              ),
            ),
          ),
          TutorialAnchor(
            id: 'visible-$id',
            child: Switch(
              key: ValueKey('visible-$id'),
              value: visible,
              onChanged: visible && !canHide ? null : onVisible,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}

/// Une durée proposée : pleine à la couleur principale quand elle est
/// choisie.
class _IntervalChip extends StatelessWidget {
  const _IntervalChip({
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
    return Material(
      color: selected ? Theme.of(context).colorScheme.primary : palette.tile,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 44,
          constraints: const BoxConstraints(minWidth: 72),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          // `widthFactor: 1` : la largeur du texte, pas celle du Wrap.
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : palette.foreground,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un choix de [CarouselSettingsPage] : icône, titre et une phrase qui dit
/// ce qui se passera. Choisi, il prend la couleur principale.
class LiveLockChoice extends StatelessWidget {
  const LiveLockChoice({
    super.key,
    required this.title,
    required this.detail,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String detail;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final foreground = selected ? Colors.white : palette.foreground;
    final secondary = selected ? Colors.white70 : palette.muted;

    return Material(
      color: selected ? Theme.of(context).colorScheme.primary : palette.tile,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: foreground, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      detail,
                      style: TextStyle(
                        color: secondary,
                        fontSize: 13,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
