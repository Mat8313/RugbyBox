/// Ce que l'utilisateur fait pendant la visite, tel que l'app le signale.
enum TutorialAction {
  /// Une page du carrousel est à l'écran ; détail : son id.
  pageShown,

  /// Une page s'ouvre par-dessus ; détail : son nom (`match`, `team`,
  /// `settings`, `competitions`, `carousel`).
  pageOpened,

  /// On revient de la page du dessus ; détail : le nom de celle qu'on
  /// quitte.
  pageClosed,

  /// Un onglet de la page d'un match ; détail : `lineup`, `form`,
  /// `timeline`.
  matchTab,

  /// L'autre équipe dans la composition.
  lineupSwitched,

  /// Un onglet de la fiche d'équipe ; détail : `season`, `form`,
  /// `matches`.
  teamTab,

  /// Un match touché dans le Multiplex passe en grand.
  multiplexEnlarged,

  /// L'animation d'essai est finie (touchée ou arrivée au bout).
  celebrationDone,

  /// Réglages du carrousel : la page d'accueil a changé.
  carouselHome,

  /// Réglages du carrousel : une page est masquée ou remise.
  carouselVisible,

  /// Réglages du carrousel : une page a changé de place.
  carouselMoved,

  /// Réglages du carrousel : la durée par page a changé.
  carouselInterval,

  /// Réglages du carrousel : la page gardée pendant un match a changé.
  liveLock,

  /// L'écran « éteint » de la visite a été touché.
  screenWoken,

  /// Le bouton de la bulle.
  bubbleButton,
}

/// Ce que fait le bouton de la bulle, en plus de passer à la suite.
enum TutorialEffect {
  /// Rien de plus.
  none,

  /// Le favori marque un essai dans la démo.
  scoreTry,

  /// Fin de la visite.
  finish,
}

/// Le geste que la main animée montre.
enum TutorialGesture {
  /// Un appui sur la cible (ou sur le bouton de la bulle).
  tap,

  /// Glisser vers la gauche, n'importe où.
  swipe,

  /// Garder le doigt appuyé, n'importe où.
  longPress,

  /// Pas de main (l'animation d'essai, l'écran de nuit).
  none,
}

/// Une étape de la visite : une phrase courte, une cible à éclairer (ou
/// aucune), et le geste attendu pour passer à la suivante.
class const TutorialStep({
  /// La phrase de la bulle : courte, à lire d'un coup d'œil.
  required final String text,

  /// Le geste qui fait passer à l'étape suivante.
  required final TutorialAction waitFor,

  /// Le détail exigé du geste (`null` : n'importe lequel).
  final String? detail,

  /// La cible éclairée (`TutorialAnchor.id`), `null` pour aucune.
  final String? target,

  /// Assombrir le reste de l'écran (et le rendre intouchable). Faux pour
  /// les gestes qui se font n'importe où (glisser, appui long).
  final bool dim = true,

  /// Le texte du bouton de la bulle, s'il y en a un.
  final String? button,

  /// Ce que fait ce bouton.
  final TutorialEffect effect = TutorialEffect.none,

  /// L'écran fait semblant d'être éteint (la nuit) : tout noir, un appui
  /// le rallume.
  final bool night = false,
}) {
  /// [action] (et son [actionDetail]) fait-il avancer cette étape ?
  bool accepts(TutorialAction action, String? actionDetail) =>
      action == waitFor && (detail == null || detail == actionDetail);

  /// Le geste que montre la main : glisser pour changer de page, appui
  /// long pour les réglages, sinon un appui sur la cible ou le bouton.
  TutorialGesture get gesture => switch (waitFor) {
    TutorialAction.pageShown => TutorialGesture.swipe,
    TutorialAction.pageOpened when detail == TutorialPages.settings =>
      TutorialGesture.longPress,
    TutorialAction.celebrationDone ||
    TutorialAction.screenWoken => TutorialGesture.none,
    _ => TutorialGesture.tap,
  };
}

/// Les noms des pages qui s'ouvrent par-dessus l'accueil.
abstract final class TutorialPages {
  static const match = 'match';
  static const team = 'team';
  static const settings = 'settings';
  static const competitions = 'competitions';
  static const carousel = 'carousel';
}

/// La visite : tous les gestes de la box, une phrase courte chacun.
/// [club] : le nom du favori ; [opponent] : son adversaire dans la démo ;
/// [standingsPage] : l'id de la page du classement du Top 14.
List<TutorialStep> tutorialScript({
  required String club,
  required String opponent,
  required String standingsPage,
}) {
  const button = TutorialAction.bubbleButton;
  const shown = TutorialAction.pageShown;
  const opened = TutorialAction.pageOpened;
  const closed = TutorialAction.pageClosed;

  return [
    // Bienvenue.
    TutorialStep(
      text: '$club joue en ce moment ! Faisons un petit tour.',
      waitFor: button,
      button: 'C’est parti !',
    ),

    // Le match du favori.
    const TutorialStep(
      text: 'Touchez pour ouvrir le match.',
      waitFor: opened,
      detail: TutorialPages.match,
      target: 'favorite-page',
    ),
    const TutorialStep(
      text: 'Tout le match, action par action.',
      waitFor: TutorialAction.matchTab,
      detail: 'timeline',
      target: 'match-tab-timeline',
    ),
    const TutorialStep(
      text: 'Ici, les joueurs sur le terrain.',
      waitFor: TutorialAction.matchTab,
      detail: 'lineup',
      target: 'match-tab-lineup',
    ),
    const TutorialStep(
      text: 'Et ceux d’en face.',
      waitFor: TutorialAction.lineupSwitched,
      target: 'lineup-switch-away',
    ),
    const TutorialStep(
      text: 'Avant le match : leurs derniers résultats.',
      waitFor: TutorialAction.matchTab,
      detail: 'form',
      target: 'match-tab-form',
    ),
    TutorialStep(
      text: 'Touchez $opponent pour voir sa fiche.',
      waitFor: opened,
      detail: TutorialPages.team,
      target: 'header-team-away',
    ),
    const TutorialStep(
      text: 'Ses prochains matchs.',
      waitFor: TutorialAction.teamTab,
      detail: 'matches',
      target: 'team-tab-matches',
    ),
    const TutorialStep(
      text: 'On revient au match.',
      waitFor: closed,
      detail: TutorialPages.team,
      target: 'back',
    ),
    const TutorialStep(
      text: 'Et à l’accueil.',
      waitFor: closed,
      detail: TutorialPages.match,
      target: 'back',
    ),

    // Un essai.
    TutorialStep(
      text: 'Quand $club marque, la box fait la fête.',
      waitFor: button,
      button: 'Marquer un essai',
      effect: TutorialEffect.scoreTry,
    ),
    const TutorialStep(
      text: 'Touchez pour fermer.',
      waitFor: TutorialAction.celebrationDone,
      dim: false,
    ),

    // Les pages du carrousel.
    const TutorialStep(
      text: 'Glissez pour voir les autres pages.',
      waitFor: shown,
      detail: 'multiplex',
      dim: false,
    ),
    const TutorialStep(
      text: 'Tous les matchs en même temps. Touchez-en un.',
      waitFor: TutorialAction.multiplexEnlarged,
      target: 'multiplex-small',
    ),
    const TutorialStep(
      text: 'Glissez encore.',
      waitFor: shown,
      detail: 'live',
      dim: false,
    ),
    const TutorialStep(
      text: 'Un autre match en direct. Glissez.',
      waitFor: shown,
      detail: 'matches',
      dim: false,
    ),
    TutorialStep(
      text: 'Les matchs du jour. Encore une fois.',
      waitFor: shown,
      detail: standingsPage,
      dim: false,
    ),

    // Les réglages.
    const TutorialStep(
      text: 'Le classement, en direct. Gardez le doigt appuyé.',
      waitFor: opened,
      detail: TutorialPages.settings,
      dim: false,
    ),
    const TutorialStep(
      text: 'Ici, votre club et le sens de l’écran. Ouvrons le carrousel.',
      waitFor: opened,
      detail: TutorialPages.carousel,
      target: 'settings-carousel',
    ),
    const TutorialStep(
      text: 'Touchez l’étoile : la box démarrera sur cette page.',
      waitFor: TutorialAction.carouselHome,
      target: 'home-matches',
    ),
    const TutorialStep(
      text: 'Cachez une page.',
      waitFor: TutorialAction.carouselVisible,
      target: 'visible-live',
    ),
    const TutorialStep(
      text: 'Changez l’ordre.',
      waitFor: TutorialAction.carouselMoved,
      target: 'down-favorite',
    ),
    const TutorialStep(
      text: 'Le temps passé sur chaque page.',
      waitFor: TutorialAction.carouselInterval,
      target: 'carousel-interval',
    ),
    const TutorialStep(
      text: 'Pendant un match, quelle page garder ?',
      waitFor: TutorialAction.liveLock,
      target: 'carousel-lock',
    ),
    const TutorialStep(
      text: 'On remettra tout comme avant. Revenez en arrière.',
      waitFor: closed,
      detail: TutorialPages.carousel,
      target: 'back',
    ),
    const TutorialStep(
      text: 'Ici, vos compétitions.',
      waitFor: opened,
      detail: TutorialPages.competitions,
      target: 'settings-competitions',
    ),
    const TutorialStep(
      text: 'Cochez celles que vous aimez, puis revenez.',
      waitFor: closed,
      detail: TutorialPages.competitions,
      target: 'back',
      // Les cases doivent rester touchables : la flèche garde son anneau.
      dim: false,
    ),
    const TutorialStep(
      text: 'Ce bouton remet tous les réglages par défaut. Pas besoin ici !',
      waitFor: button,
      target: 'settings-reset',
      button: 'D’accord',
    ),
    const TutorialStep(
      text: 'On ferme.',
      waitFor: closed,
      detail: TutorialPages.settings,
      target: 'back',
    ),

    // La nuit.
    const TutorialStep(
      text: 'La nuit, l’écran dort.\nTouchez-le pour le réveiller.',
      waitFor: TutorialAction.screenWoken,
      night: true,
    ),

    // Fin.
    const TutorialStep(
      text:
          'Bravo, vous connaissez tout ! La visite est dans les réglages '
          'si besoin.',
      waitFor: button,
      button: 'Terminer',
      effect: TutorialEffect.finish,
    ),
  ];
}
