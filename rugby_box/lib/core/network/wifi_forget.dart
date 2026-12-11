import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Oublie les Wi-Fi que la box a retenus : après une remise à zéro, elle
/// ne se reconnecte plus seule et le portail « RugbyBox » revient.
abstract interface class WifiForget {
  /// Vrai si les réseaux sont oubliés. Ne lève jamais : une remise à zéro
  /// des réglages ne doit pas échouer à cause du Wi-Fi.
  Future<bool> forgetNetworks();
}

/// Rien à oublier (PC, web, tests) : le Wi-Fi n'est pas celui de la box.
class NoWifiForget implements WifiForget {
  const NoWifiForget();

  @override
  Future<bool> forgetNetworks() async => false;
}

/// Aucun oubli par défaut ; `bootstrap()` fournit celui du Pi.
final wifiForgetProvider = Provider<WifiForget>((ref) => const NoWifiForget());
