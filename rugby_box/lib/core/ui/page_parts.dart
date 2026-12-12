import 'package:flutter/material.dart';

import 'box_palette.dart';
import 'centered_message.dart';

// Les morceaux communs aux pages ouvertes par-dessus le carrousel (page
// d'un match, fiche d'une équipe).

/// Un onglet : un trait sous le texte quand il est ouvert.
class PageTab extends StatelessWidget {
  const PageTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = BoxPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? palette.foreground : palette.tile,
              width: selected ? 2.5 : 1,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? palette.foreground : palette.muted,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Panne prévue : « indisponible, nouvel essai » ; bug : message neutre.
class UnavailableMessage extends StatelessWidget {
  const UnavailableMessage(this.error, this.what, {super.key});

  final Object error;
  final String what;

  @override
  Widget build(BuildContext context) => CenteredMessage(
    error is Exception
        ? '$what indisponible pour le moment.\nNouvel essai dans 1 minute.'
        : 'Un problème est survenu.',
  );
}

class PageSpinner extends StatelessWidget {
  const PageSpinner({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: CircularProgressIndicator(color: BoxPalette.of(context).muted),
  );
}

/// Le titre d'un bloc : petites capitales grises, un widget facultatif à
/// droite.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: BoxPalette.of(context).muted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Une ligne grise à la place d'une liste vide.
class EmptyLine extends StatelessWidget {
  const EmptyLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Text(
      text,
      style: TextStyle(color: BoxPalette.of(context).muted, fontSize: 14),
    ),
  );
}
