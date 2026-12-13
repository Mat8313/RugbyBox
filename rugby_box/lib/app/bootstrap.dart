import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

import '../core/config/app_config.dart';
import '../core/data/data_providers.dart';
import '../core/data/espn/asset_espn_data_source.dart';
import '../core/data/espn/caching_espn_data_source.dart';
import '../core/data/espn/http_espn_data_source.dart';
import '../core/display/backlight.dart';
import '../core/display/default_backlight.dart';
import '../core/logos/default_logo_files.dart';
import '../core/logos/team_logos.dart';
import '../core/network/default_wifi_forget.dart';
import '../core/network/default_wifi_state.dart';
import '../core/network/wifi_forget.dart';
import '../core/network/wifi_state.dart';
import '../core/storage/default_json_store.dart';
import '../core/storage/heartbeat.dart';
import '../core/storage/storage_providers.dart';
import '../core/time/clock_sync.dart';
import '../core/time/default_clock_sync.dart';
import '../features/settings/presentation/settings_notifier.dart';
import '../features/tutorial/presentation/tutorial_notifier.dart';
import 'rugby_box_app.dart';
import 'screen_power.dart';
import 'splash.dart';

/// Assemble et démarre l'application. Appelé une seule fois, par un `main`.
///
/// Lit les réglages sur la carte avant le premier affichage : l'app part
/// directement avec le bon favori et la bonne orientation.
Future<void> bootstrap(
  AppConfig config, {
  Widget Function(Widget app)? wrap,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  _listenToLogs();

  final store = createDefaultJsonStore();
  final settings = await loadSettings(store);
  final client = http.Client();
  final espn = HttpEspnDataSource(client: client);
  final assets = AssetEspnDataSource(bundle: rootBundle);

  Widget app = const RugbyBoxApp();
  if (wrap != null) app = wrap(app);
  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        jsonStoreProvider.overrideWithValue(store),
        initialSettingsProvider.overrideWithValue(settings),
        clockSyncCheckProvider.overrideWithValue(createDefaultClockSyncCheck()),
        splashVisibleProvider.overrideWith(() => SplashNotifier(enabled: true)),
        screenOnProvider.overrideWith(() => ScreenOnNotifier(enabled: true)),
        backlightProvider.overrideWithValue(createDefaultBacklight()),
        wifiStateReaderProvider.overrideWithValue(
          createDefaultWifiStateReader(),
        ),
        wifiForgetProvider.overrideWithValue(createDefaultWifiForget()),
        // Fichiers embarqués pour développer hors ligne, sinon la vraie API,
        // dont le dernier classement est gardé sur la carte.
        espnDataSourceProvider.overrideWithValue(
          config.useMockData
              ? assets
              : CachingEspnDataSource(inner: espn, store: store),
        ),
        // Les feuilles de match : demandées à l'ouverture d'un match.
        espnSummarySourceProvider.overrideWithValue(
          config.useMockData ? assets : espn,
        ),
        // La visite guidée lit ses données de démo à la place d'ESPN.
        demoSourcesProvider.overrideWith((ref) {
          final demo = ref.watch(demoDataSourceProvider);
          return demo == null ? null : (data: demo, summary: demo);
        }),
        // Les écussons, téléchargés une fois puis gardés sur la carte.
        teamLogosProvider.overrideWithValue(
          TeamLogos(client: client, files: createDefaultLogoFiles()),
        ),
      ],
      child: app,
    ),
  );
  // Après le premier affichage : la version tient debout.
  WidgetsBinding.instance.addPostFrameCallback((_) => writeHeartbeat(store));
}

/// Le seul écouteur des logs : une ligne par entrée sur la sortie standard,
/// que systemd transmet à journald (`journalctl -u rugbybox`).
///
/// Pas d'heure dans la ligne : journald date déjà chaque ligne, et le Pi
/// peut avoir une heure fausse avant la synchro NTP.
void _listenToLogs() {
  Logger.root.level = Level.INFO;
  Logger.root.onRecord.listen((record) {
    final error = record.error == null ? '' : ' (${record.error})';
    // La sortie standard est justement la destination voulue.
    // ignore: avoid_print
    print('${record.level.name} ${record.loggerName}: ${record.message}$error');
  });
}
