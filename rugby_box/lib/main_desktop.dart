import 'app/bootstrap.dart';
import 'core/config/app_config.dart';
import 'dev/screen_simulator.dart';

/// Point d'entrée de développement (PC).
Future<void> main() async {
  await bootstrap(
    const AppConfig(useMockData: true),
    wrap: (app) => ScreenSimulator(child: app),
  );
}
