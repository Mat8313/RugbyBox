import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/team.dart';
import '../logos/team_logos.dart';
import 'club_colors.dart';

/// L'écusson du club, ou à défaut une pastille ronde à ses couleurs avec
/// son sigle : pendant le téléchargement, sans réseau, ou pour un club
/// qu'ESPN n'a pas (Bayonne, Perpignan, Vannes).
class ClubBadge extends ConsumerWidget {
  const ClubBadge(this.team, {super.key, this.size = 48});

  final Team team;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logo = ref.watch(teamLogoProvider(team.id)).value;
    final pastille = _Pastille(team: team, size: size);
    if (logo == null) return pastille;

    final image = Image.memory(
      logo,
      key: ValueKey('logo-${team.id}'),
      fit: BoxFit.contain,
      // Décodé à la taille affichée, pas en 500 px : la mémoire du Pi
      // (1 Go) ne garde que ce qui sert.
      cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
      filterQuality: FilterQuality.medium,
      semanticLabel: team.name,
      errorBuilder: (_, _, _) => pastille,
    );
    // Pas de fond, même pour un écusson sombre sur fond noir : essayé
    // (disque blanc), jugé moins beau sur la box que l'écusson brut.
    return SizedBox.square(dimension: size, child: image);
  }
}

class _Pastille extends StatelessWidget {
  const _Pastille({required this.team, required this.size});

  final Team team;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = clubColorsOf(team.shortName);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      // Le sigle remplit la largeur utile du rond, quelle que soit sa
      // longueur : « RCT » et « USAP » restent lisibles même à 24 px.
      padding: EdgeInsets.symmetric(horizontal: size * 0.14),
      decoration: BoxDecoration(
        color: colors.primary,
        shape: BoxShape.circle,
        // Fin contour sur fond sombre : une pastille noire (Toulouse) ne
        // disparaît pas dans le noir.
        border: isDark ? Border.all(color: const Color(0x38FFFFFF)) : null,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          team.shortName,
          style: TextStyle(
            color: colors.onPrimary,
            fontSize: size * 0.4,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        ),
      ),
    );
  }
}
