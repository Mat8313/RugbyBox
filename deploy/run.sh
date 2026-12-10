#!/bin/sh
# Lance la version de l'app qui se trouve dans le même dossier que ce
# script. Copié dans chaque version par deploy.ps1 : les options d'affichage
# voyagent avec la version, et le service systemd ne change jamais.
#
# --pixel-ratio 1.5 : sans lui, flutter-pi choisit ~1 et l'UI est
#   méconnaissable ; avec, rendu identique au simulateur Windows.
# -r 90 : l'écran est en portrait natif ; on le pose en paysage, et c'est
#   l'app qui tourne l'image si on choisit « Portrait » dans les réglages.
set -eu
here=$(dirname "$(readlink -f "$0")")
exec /usr/local/bin/flutter-pi --release --pixel-ratio 1.5 -r 90 "$here"
