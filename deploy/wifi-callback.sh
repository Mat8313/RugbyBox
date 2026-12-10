#!/bin/sh
# Appelé par comitup à chaque changement d'état du Wi-Fi, avec HOTSPOT,
# CONNECTING ou CONNECTED. Installé par install.sh dans
# /usr/local/lib/rugbybox/ (comitup.conf : external_callback).
#
# Écrit l'état dans /run/rugbybox-wifi/state, que l'app relit toutes les
# 3 s (wifiStateFile, lib/core/network/wifi_state.dart). /run est en
# mémoire : rien n'est écrit sur la carte.
set -eu

dir=${RUGBYBOX_WIFI_DIR:-/run/rugbybox-wifi}

case "${1:-}" in
  HOTSPOT | CONNECTING | CONNECTED) ;;
  *) exit 0 ;;
esac

mkdir -p "$dir"
chmod 755 "$dir"
# Écrit à côté puis renomme : l'app ne lit jamais un fichier à moitié écrit.
printf '%s\n' "$1" > "$dir/state.tmp"
chmod 644 "$dir/state.tmp"
mv "$dir/state.tmp" "$dir/state"
