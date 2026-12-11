#!/bin/sh
# Remise à zéro de la box : oublie les Wi-Fi retenus, puis relance comitup,
# qui ne trouve plus de réseau connu et diffuse « RugbyBox » (le QR code
# revient à l'écran).
#
# Installé par install.sh dans /usr/local/lib/rugbybox/, propriétaire root.
# L'app le lance par « sudo -n », autorisé pour ce seul fichier : il ne
# prend aucun argument, il ne fait que ça.
set -eu

# Seuls les réseaux où la box est cliente (mode « infrastructure ») : les
# points d'accès de comitup (mode « ap ») restent, il en a besoin.
# Par UUID : un nom de réseau peut contenir « : » ou des espaces.
nmcli -t -f UUID,TYPE connection show | while IFS=: read -r uuid type; do
  [ "$type" = 802-11-wireless ] || continue
  mode=$(nmcli -g 802-11-wireless.mode connection show "$uuid")
  [ "$mode" = ap ] && continue
  nmcli connection delete "$uuid"
done

systemctl restart comitup.service
