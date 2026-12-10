import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../../core/storage/json_store.dart';
import '../../../core/storage/storage_providers.dart';
import '../data/settings_codec.dart';
import '../domain/settings.dart';

final _log = Logger('Settings');

/// Nom du document des réglages dans le store (`reglages.json`).
const settingsDocument = 'reglages';

/// Lit les réglages dans [store] (valeurs par défaut s'il n'y en a pas).
///
/// Appelé une fois par `bootstrap()`, avant d'afficher quoi que ce soit :
/// l'app démarre directement avec le bon favori et la bonne orientation.
Future<Settings> loadSettings(JsonStore store) async =>
    settingsFromJson(await store.read(settingsDocument));

/// Les réglages lus au démarrage. Valeurs par défaut sans `bootstrap()`
/// (tests).
final initialSettingsProvider = Provider<Settings>((ref) => const Settings());

/// Les réglages courants. L'écran de réglages les change, le reste de l'app
/// les lit.
final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(
  SettingsNotifier.new,
);

/// Tient les réglages en mémoire et les recopie sur la carte à chaque
/// changement.
class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() => ref.read(initialSettingsProvider);

  Future<void> setFavoriteTeam(String teamId) =>
      _update(state.copyWith(favoriteTeamId: teamId));

  Future<void> setOrientation(ScreenOrientation orientation) =>
      _update(state.copyWith(orientation: orientation));

  /// Applique [next] tout de suite, puis l'enregistre.
  ///
  /// Une écriture ratée (carte pleine, en lecture seule) ne doit pas
  /// annuler le choix à l'écran : il vaudra jusqu'au prochain redémarrage.
  Future<void> _update(Settings next) async {
    if (next == state) return; // rien à écrire : on ménage la carte SD
    state = next;
    try {
      await ref
          .read(jsonStoreProvider)
          .write(settingsDocument, settingsToJson(next));
    } on Exception catch (error) {
      _log.warning('Réglages non enregistrés, gardés en mémoire', error);
    }
  }
}
