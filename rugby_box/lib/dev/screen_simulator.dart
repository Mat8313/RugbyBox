import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/day_night.dart';
import '../core/data/competitions.dart';
import '../core/data/espn/espn_team_names.dart';
import '../core/domain/match.dart';
import '../core/domain/team.dart';
import '../features/celebration/domain/score_event.dart';
import '../features/celebration/presentation/celebration_queue.dart';
import '../features/favorite/presentation/favorite_providers.dart';

/// Affiche l'app dans un cadre de la taille de l'écran du Pi, mis à
/// l'échelle de la fenêtre du PC, avec des boutons pour le faire pivoter et
/// passer du jour à la nuit. Développement uniquement.
///
/// L'écran : le Touch Display 2 (1280×720 pixels physiques). Par défaut,
/// `devicePixelRatio` de 1,5 (option `--pixel-ratio 1.5` de flutter-pi),
/// soit 853×480 pixels logiques. Sans cette option, flutter-pi choisit son
/// propre ratio et le rendu ne correspond plus : le bouton « Ratio » montre
/// l'app à d'autres ratios, pour vérifier qu'elle tient sur un écran plus
/// petit ou plus grand.
class ScreenSimulator extends ConsumerStatefulWidget {
  const ScreenSimulator({
    super.key,
    required this.child,
    this.physicalSize = const Size(1280, 720),
  });

  final Widget child;

  /// Taille de l'écran en paysage, en pixels physiques.
  final Size physicalSize;

  @override
  ConsumerState<ScreenSimulator> createState() => _ScreenSimulatorState();
}

class _ScreenSimulatorState extends ConsumerState<ScreenSimulator> {
  /// Le premier est celui du boîtier.
  static const _ratios = [1.5, 2.0, 1.0];

  bool _isLandscape = true;
  int _ratioIndex = 0;

  /// `--dart-define=DEMO_ESSAIS=true` : un faux essai toutes les 7 s, une
  /// fois en paysage, une fois en portrait, pour regarder l'animation sans
  /// toucher à rien.
  static const _demoTries = bool.fromEnvironment('DEMO_ESSAIS');
  Timer? _demoTimer;

  @override
  void initState() {
    super.initState();
    if (_demoTries) {
      _demoTimer = Timer.periodic(const Duration(seconds: 7), (_) {
        if (ref.read(celebrationQueueProvider).isNotEmpty) return;
        // Un essai en paysage, le suivant en portrait.
        setState(() => _isLandscape = _fakeScores.isEven);
        _fakeScore();
      });
    }
  }

  @override
  void dispose() {
    _demoTimer?.cancel();
    super.dispose();
  }

  /// Faux relevés d'ESPN : à chaque appui, le match du favori avance d'un
  /// relevé, et la vraie règle ([scoreEvents]) décide des animations.
  int _fakeScores = 0;
  Match? _demoMatch;

  /// Points du favori et de l'adversaire entre deux relevés : seul, l'autre
  /// seul, puis les deux en même temps (deux animations à la suite).
  static const _demoSteps = [(5, 0), (0, 7), (7, 3), (3, 5)];

  void _fakeScore() {
    final teamId = ref.read(favoriteTeamIdProvider);
    final before = _demoMatch ??=
        ref.read(favoriteMatchProvider).value ?? _demoStart(teamId);
    final (favorite, opponent) = _demoSteps[_fakeScores++ % _demoSteps.length];
    final favoriteHome = before.homeTeam.id == teamId;
    final after = before.copyWith(
      homeScore: (before.homeScore ?? 0) + (favoriteHome ? favorite : opponent),
      awayScore: (before.awayScore ?? 0) + (favoriteHome ? opponent : favorite),
    );
    _demoMatch = after;
    scoreEvents(
      before,
      after,
    ).forEach(ref.read(celebrationQueueProvider.notifier).add);
  }

  /// Sans match du favori aujourd'hui : le favori reçoit le premier autre
  /// club de la table, à 7-10.
  Match _demoStart(String teamId) {
    Team team(String id) {
      final labels = espnTeamNames[id];
      return Team(
        id: id,
        name: labels?.name ?? 'Favori',
        shortName: labels?.shortName ?? 'FAV',
      );
    }

    return Match(
      id: 'demo',
      competition: top14,
      kickoffUtc: DateTime.now().toUtc(),
      status: MatchStatus.inProgress,
      homeTeam: team(teamId),
      awayTeam: team(espnTeamNames.keys.firstWhere((id) => id != teamId)),
      homeScore: 7,
      awayScore: 10,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ratio = _ratios[_ratioIndex];
    final landscape = widget.physicalSize / ratio;
    final size = _isLandscape ? landscape : landscape.flipped;
    final isNight = ref.watch(brightnessProvider) == Brightness.dark;

    // Hors de `MaterialApp` : pas de thème ni de sens d'écriture, on les
    // fournit à la main pour les boutons.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFF3A3F4B),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FittedBox(
                    child: SizedBox.fromSize(
                      size: size,
                      child: ClipRect(
                        child: MediaQuery(
                          data: MediaQuery.of(context)
                              .copyWith(size: size, devicePixelRatio: 1),
                          child: widget.child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _SimulatorButton(label: '🏉 Essai', onTap: _fakeScore),
                  const SizedBox(width: 8),
                  _SimulatorButton(
                    label: 'Ratio $ratio',
                    onTap: () => setState(
                      () => _ratioIndex = (_ratioIndex + 1) % _ratios.length,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SimulatorButton(
                    label: isNight ? '☀ Jour' : '☾ Nuit',
                    onTap: () => ref.read(brightnessProvider.notifier).toggle(),
                  ),
                  const SizedBox(width: 8),
                  _SimulatorButton(
                    label: _isLandscape ? '⟳ Portrait' : '⟳ Paysage',
                    onTap: () => setState(() => _isLandscape = !_isLandscape),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SimulatorButton extends StatelessWidget {
  const _SimulatorButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
      ),
    );
  }
}
