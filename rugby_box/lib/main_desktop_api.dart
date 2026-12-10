import 'app/bootstrap.dart';
import 'core/config/app_config.dart';
import 'dev/screen_simulator.dart';

/// Point d'entrée de développement (PC) sur la vraie API ESPN, dans le
/// simulateur d'écran : pour voir l'app avec les données du jour.
Future<void> main() async {
  await bootstrap(
    const AppConfig(useMockData: false),
    wrap: (app) => ScreenSimulator(child: app),
  );
}
