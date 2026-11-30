import 'package:flutter/material.dart';

import '../domain/team.dart';
import 'club_colors.dart';

/// Pastille ronde aux couleurs du club, avec son sigle.
///
/// Tient la place du logo : les vrais logos seront ajoutés sur le boîtier
/// seulement, hors du dépôt.
class ClubBadge extends StatelessWidget {
  const ClubBadge(this.team, {super.key, this.size = 48});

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
