import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ui/app_colors.dart';
import '../core/ui/box_palette.dart';
import '../core/ui/brand_mark.dart';
import '../features/favorite/presentation/favorite_providers.dart';

/// L'écran de marque du démarrage, le temps que les données arrivent :
/// un ballon aux couleurs du favori, le nom de la box, une fine barre de
/// chargement. Rien d'animé de coûteux pour le GPU du Pi.
class SplashPage extends ConsumerWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BoxPalette.of(context);
    final accent = ref.watch(favoriteAccentProvider) ?? AppColors.highlight;
    return ColoredBox(
      color: palette.background,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BrandMark(accent: accent),
                const SizedBox(height: 20),
                SizedBox(
                  width: 120,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      color: accent,
                      backgroundColor: palette.tile,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Chargement des matchs…',
                  style: TextStyle(color: palette.muted, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
