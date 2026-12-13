import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/wifi_state.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/box_palette.dart';
import '../../../core/ui/brand_mark.dart';
import '../../favorite/presentation/favorite_providers.dart';
import '../../settings/domain/settings.dart';
import '../../settings/presentation/settings_notifier.dart';
import '../../settings/presentation/settings_page.dart';
import '../../tutorial/presentation/tutorial_notifier.dart';
import '../../wifi/presentation/wifi_setup_page.dart';

/// Les étapes du parcours, dans l'ordre.
enum OnboardingStep { welcome, wifi, club, orientation, competitions }

/// Le parcours du premier démarrage : accueil, Wi-Fi, équipe, sens de la
/// box, compétitions, puis la visite guidée sur les vrais écrans. Montré à
/// la place du carrousel tant que `Settings.setupDone` est faux.
///
/// Chaque choix s'applique et s'enregistre tout de suite (mêmes réglages
/// que la page Réglages) : une coupure au milieu ne perd rien, le parcours
/// reprend simplement au début. L'étape courante n'est qu'un état
/// d'affichage, gardé dans le widget.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  var _step = OnboardingStep.welcome;

  void _go(int delta) =>
      setState(() => _step = OnboardingStep.values[_step.index + delta]);

  void _next() => _go(1);

  void _back() => _go(-1);

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final notifier = ref.read(settingsProvider.notifier);
    final settings = ref.watch(settingsProvider);

    final Widget page = switch (_step) {
      OnboardingStep.welcome => _WelcomeStep(onStart: _next),
      OnboardingStep.wifi => _WifiStep(onBack: _back, onNext: _next),
      OnboardingStep.club => _StepFrame(
        step: _step,
        title: 'Votre équipe',
        subtitle:
            'Ses matchs passent en premier, et la box prend ses couleurs.',
        onBack: _back,
        onNext: _next,
        child: LayoutBuilder(
          builder: (context, constraints) => ClubGrid(
            columns: constraints.maxWidth > constraints.maxHeight ? 7 : 4,
            selectedId: settings.favoriteTeamId,
            onSelected: notifier.setFavoriteTeam,
          ),
        ),
      ),
      OnboardingStep.orientation => _StepFrame(
        step: _step,
        title: 'Sens de la box',
        subtitle:
            'Posez la box comme vous allez la garder : l’écran tourne '
            'aussitôt.',
        onBack: _back,
        onNext: _next,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  settings.orientation == ScreenOrientation.portrait
                      ? Icons.stay_current_portrait_rounded
                      : Icons.stay_current_landscape_rounded,
                  size: 88,
                  color: palette.muted,
                ),
                const SizedBox(height: 16),
                OrientationChoice(
                  value: settings.orientation,
                  onChanged: notifier.setOrientation,
                ),
              ],
            ),
          ),
        ),
      ),
      OnboardingStep.competitions => _StepFrame(
        step: _step,
        title: 'Compétitions suivies',
        subtitle:
            'Leurs matchs s’affichent, et leur classement quand elles '
            'jouent.',
        onBack: _back,
        // Fini : l'accueil, et la visite guidée par-dessus.
        onNext: () {
          notifier.completeSetup();
          ref.read(tutorialProvider.notifier).start();
        },
        nextLabel: 'Visiter la box',
        child: LayoutBuilder(
          builder: (context, constraints) => CompetitionGrid(
            columns: constraints.maxWidth > constraints.maxHeight ? 2 : 1,
          ),
        ),
      ),
    };

    return ColoredBox(
      color: palette.background,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(
          key: ValueKey('onboarding-${_step.name}'),
          child: page,
        ),
      ),
    );
  }
}

/// Le cadre commun des étapes : titre et avancement en haut, contenu au
/// milieu, « Retour » et le bouton principal en bas.
class _StepFrame extends StatelessWidget {
  const _StepFrame({
    required this.step,
    required this.child,
    required this.onBack,
    required this.onNext,
    this.title,
    this.subtitle,
    this.nextLabel = 'Suivant',
    this.nextIsSecondary = false,
  });

  final OnboardingStep step;
  final String? title;
  final String? subtitle;
  final Widget child;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final String nextLabel;

  /// Un bouton discret (« Plus tard ») plutôt que le bouton plein.
  final bool nextIsSecondary;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: title == null
                      ? const SizedBox.shrink()
                      : Text(
                          title!,
                          style: TextStyle(
                            color: palette.foreground,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
                _Progress(step: step),
              ],
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 10),
                child: Text(
                  subtitle!,
                  style: TextStyle(color: palette.muted, fontSize: 14),
                ),
              ),
            Expanded(child: child),
            const SizedBox(height: 10),
            Row(
              children: [
                TextButton.icon(
                  onPressed: onBack,
                  style: TextButton.styleFrom(
                    foregroundColor: palette.muted,
                    textStyle: const TextStyle(fontSize: 16),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Retour'),
                ),
                const Spacer(),
                if (nextIsSecondary)
                  TextButton(
                    onPressed: onNext,
                    style: TextButton.styleFrom(
                      foregroundColor: palette.foreground,
                      textStyle: const TextStyle(fontSize: 16),
                    ),
                    child: Text(nextLabel),
                  )
                else
                  _PrimaryButton(label: nextLabel, onPressed: onNext),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(150, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

/// « 2 / 4 » et une pastille par étape (l'accueil ne compte pas).
class _Progress extends StatelessWidget {
  const _Progress({required this.step});

  final OnboardingStep step;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final total = OnboardingStep.values.length - 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= total; i++)
          Container(
            width: i == step.index ? 18 : 8,
            height: 8,
            margin: const EdgeInsets.only(left: 5),
            decoration: BoxDecoration(
              color: i <= step.index ? primary : palette.tile,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        const SizedBox(width: 10),
        Text(
          '${step.index} / $total',
          style: TextStyle(color: palette.muted, fontSize: 13),
        ),
      ],
    );
  }
}

/// L'accueil : la marque, une phrase, un bouton.
class _WelcomeStep extends ConsumerWidget {
  const _WelcomeStep({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BoxPalette.of(context);
    final accent = ref.watch(favoriteAccentProvider) ?? AppColors.highlight;
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandMark(accent: accent),
              const SizedBox(height: 18),
              Text(
                'Bienvenue !',
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Quelques réglages, et les matchs s’affichent.',
                style: TextStyle(color: palette.muted, fontSize: 15),
              ),
              const SizedBox(height: 26),
              _PrimaryButton(label: 'Commencer', onPressed: onStart),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le Wi-Fi : le QR code de comitup tant que la box n'a pas de réseau,
/// puis une coche. On peut passer : la page Wi-Fi reviendra d'elle-même
/// tant que la box restera sans réseau.
class _WifiStep extends ConsumerWidget {
  const _WifiStep({required this.onBack, required this.onNext});

  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = BoxPalette.of(context);
    final wifi = ref.watch(wifiStateProvider).value;

    if (wifi != null && wifi.needsSetup) {
      return _StepFrame(
        step: OnboardingStep.wifi,
        onBack: onBack,
        onNext: onNext,
        nextLabel: 'Plus tard',
        nextIsSecondary: true,
        child: WifiSetupPage(state: wifi),
      );
    }

    // Pas encore lu : un instant. Connu (ou pas de comitup, sur PC) :
    // la box a du réseau.
    final checking = wifi == null;
    return _StepFrame(
      step: OnboardingStep.wifi,
      title: 'Connexion',
      onBack: onBack,
      onNext: onNext,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (checking)
              const SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(strokeWidth: 3),
              )
            else
              Icon(
                Icons.check_circle_rounded,
                size: 72,
                color: Theme.of(context).colorScheme.primary,
              ),
            const SizedBox(height: 14),
            Text(
              checking
                  ? 'Recherche du réseau…'
                  : 'La box est connectée à Internet.',
              style: TextStyle(color: palette.foreground, fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }
}
