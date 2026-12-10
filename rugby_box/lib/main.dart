import 'app/bootstrap.dart';
import 'core/config/app_config.dart';

/// Point d'entrée de production (Raspberry Pi).
Future<void> main() async {
  await bootstrap(const AppConfig(useMockData: false));
}
