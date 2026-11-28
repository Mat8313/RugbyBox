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
      decoration: BoxDecoration(
        color: colors.primary,
        shape: BoxShape.circle,
        // Fin contour sur fond sombre : une pastille noire (Toulouse) ne
        // disparaît pas dans le noir.
        border: isDark ? Border.all(color: const Color(0x38FFFFFF)) : null,
      ),
      child: Text(
        team.shortName,
        style: TextStyle(
          color: colors.onPrimary,
          fontSize: size * 0.27,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
