import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/network/wifi_state.dart';
import '../../../core/ui/box_palette.dart';

/// Montrée à la place du carrousel tant que la box n'a pas de réseau :
/// comment lui en donner un depuis un téléphone.
///
/// Pensée pour quelqu'un qui reçoit la box sans rien savoir de comitup :
/// un QR code (l'appareil photo propose de rejoindre le Wi-Fi), et le nom
/// du réseau en clair pour qui préfère le chercher dans ses réglages.
class WifiSetupPage extends StatelessWidget {
  const WifiSetupPage({super.key, required this.state});

  final WifiState state;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return ColoredBox(
      color: palette.background,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final landscape = constraints.maxWidth > constraints.maxHeight;
            final qrSize =
                (landscape ? constraints.maxHeight : constraints.maxWidth) *
                0.5;
            final qr = _QrCard(size: qrSize);
            final steps = _Steps(state: state);
            return Padding(
              padding: const EdgeInsets.all(20),
              child: landscape
                  ? Row(
                      children: [
                        qr,
                        const SizedBox(width: 28),
                        Expanded(child: steps),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [qr, const SizedBox(height: 24), steps],
                    ),
            );
          },
        ),
      ),
    );
  }
}

/// Le QR code sur fond blanc : les appareils photo lisent mal un code
/// clair sur fond sombre (thème de nuit).
class _QrCard extends StatelessWidget {
  const _QrCard({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: QrImageView(
        key: const ValueKey('wifi-qr'),
        data: wifiJoinPayload(hotspotName),
        size: size,
        padding: EdgeInsets.zero,
        backgroundColor: Colors.white,
        semanticsLabel: 'QR code du Wi-Fi $hotspotName',
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.state});

  final WifiState state;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final body = TextStyle(
      color: palette.foreground,
      fontSize: 15,
      height: 1.3,
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Connecter la box au Wi-Fi',
            style: TextStyle(
              color: palette.foreground,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          _Step(
            number: 1,
            style: body,
            text:
                'Scannez ce code avec votre téléphone,\n'
                'ou rejoignez le Wi-Fi « $hotspotName ».',
          ),
          _Step(
            number: 2,
            style: body,
            text: 'Une page s’ouvre (sinon, allez sur $portalAddress).',
          ),
          _Step(
            number: 3,
            style: body,
            text: 'Choisissez votre Wi-Fi et son mot de passe.',
          ),
          const SizedBox(height: 14),
          _Status(state: state),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text, required this.style});

  final int number;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.tile,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: TextStyle(
                color: palette.foreground,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(text, style: style),
        ],
      ),
    );
  }
}

/// Où en est la box : en attente, ou en train d'essayer le réseau choisi.
class _Status extends StatelessWidget {
  const _Status({required this.state});

  final WifiState state;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    final connecting = state == WifiState.connecting;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (connecting)
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: palette.muted,
            ),
          )
        else
          Icon(Icons.wifi_find, size: 16, color: palette.muted),
        const SizedBox(width: 8),
        Text(
          connecting
              ? 'Connexion au Wi-Fi choisi…'
              : 'En attente d’un réseau Wi-Fi',
          style: TextStyle(color: palette.muted, fontSize: 13),
        ),
      ],
    );
  }
}
