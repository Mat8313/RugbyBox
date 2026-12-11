import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Où en est le Wi-Fi de la box, d'après comitup (`deploy/comitup.conf`).
enum WifiState {
  /// Aucun réseau connu : la box diffuse son propre Wi-Fi, [hotspotName],
  /// et attend qu'on lui en choisisse un.
  hotspot,

  /// Un réseau vient d'être choisi : la box essaie de s'y connecter.
  connecting,

  /// Connectée à un réseau.
  connected,

  /// Pas de comitup (PC, web, tests) ou fichier illisible.
  unknown;

  /// Vrai quand il faut montrer à l'écran comment connecter la box.
  bool get needsSetup => this == hotspot || this == connecting;
}

/// Nom du Wi-Fi diffusé par la box tant qu'elle n'a pas de réseau
/// (`ap_name` dans `deploy/comitup.conf`).
const hotspotName = 'RugbyBox';

/// Adresse de la page de comitup où l'on choisit le réseau.
const portalAddress = '10.41.0.1';

/// Écrit par `deploy/wifi-callback.sh` à chaque changement d'état. `/run`
/// est en mémoire : le fichier disparaît à l'arrêt, l'état aussi.
const wifiStateFile = '/run/rugbybox-wifi/state';

/// L'état écrit par le callback de comitup (`HOTSPOT`, `CONNECTING`,
/// `CONNECTED`), ou [WifiState.unknown].
WifiState parseWifiState(String? text) => switch (text?.trim().toUpperCase()) {
  'HOTSPOT' => WifiState.hotspot,
  'CONNECTING' => WifiState.connecting,
  'CONNECTED' => WifiState.connected,
  _ => WifiState.unknown,
};

/// Le texte d'un QR code qui fait rejoindre le réseau ouvert [ssid] à un
/// téléphone (format `WIFI:` reconnu par les appareils photo d'Android et
/// d'iOS). `\`, `;`, `,`, `:` et `"` s'échappent par une barre oblique
/// inverse.
String wifiJoinPayload(String ssid) {
  final escaped = ssid.replaceAllMapped(
    RegExp(r'[\\;,:"]'),
    (match) => '\\${match[0]}',
  );
  return 'WIFI:T:nopass;S:$escaped;;';
}

/// Lit l'état courant.
typedef WifiStateReader = Future<WifiState> Function();

/// Aucun lecteur par défaut (tests, web) : l'état reste
/// [WifiState.unknown], sans minuterie. `bootstrap()` fournit la vraie
/// lecture là où il y a des fichiers.
final wifiStateReaderProvider = Provider<WifiStateReader?>((ref) => null);

/// Fréquence de lecture : une lecture de fichier en mémoire, presque
/// gratuite, et l'écran réagit vite quand on choisit un réseau.
final wifiPollIntervalProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 3),
);

/// L'état du Wi-Fi, relu régulièrement ; n'émet que quand il change.
final wifiStateProvider = StreamProvider<WifiState>((ref) {
  final read = ref.watch(wifiStateReaderProvider);
  if (read == null) return Stream.value(WifiState.unknown);
  final interval = ref.watch(wifiPollIntervalProvider);

  // Une lecture tout de suite, puis une à chaque tic ; Stream.periodic
  // s'arrête quand Riverpod se désabonne.
  Stream<WifiState> poll() async* {
    yield await read();
    yield* Stream<void>.periodic(interval).asyncMap((_) => read());
  }

  return poll().distinct();
});
