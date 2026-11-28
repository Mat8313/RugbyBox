import 'package:flutter/material.dart';

import 'box_palette.dart';

/// Un message centré, aux couleurs du thème (liste vide, panne…).
class CenteredMessage extends StatelessWidget {
  const CenteredMessage(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: BoxPalette.of(context).muted, fontSize: 16),
      ),
    );
  }
}
