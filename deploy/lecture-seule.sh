#!/bin/sh
# Carte SD en lecture seule : le système est figé (overlay en mémoire, rien
# n'est écrit sur la partition système), et ce qui doit survivre à un
# redémarrage vit sur la partition de données « rugbydata », montée en /data.
#
# Prérequis : une partition ext4 étiquetée « rugbydata » (voir
# deploy/README.md, « Lecture seule »).
#
#   sudo sh lecture-seule.sh donnees     1. monte /data et y déplace les données
#   sudo sh lecture-seule.sh activer     2. pose l'overlay (lecture seule)
#   sudo sh lecture-seule.sh desactiver  maintenance : carte de nouveau inscriptible
#
# Chaque étape se termine par un redémarrage, à faire à la main.
set -eu

die() { echo "ARRÊT : $*" >&2; exit 1; }
[ "$(id -u)" -eq 0 ] || die "à lancer avec sudo"

# Ce qui doit survivre, « chemin du système:dossier sur /data » :
#   versions de l'app (OTA) et updater, réglages et caches de l'app, versions
#   refusées par l'updater, Wi-Fi choisis par le portail, état de comitup,
#   dernière heure connue (heure plausible avant la synchro NTP), journal.
PERSISTENT="
/opt/rugbybox:opt-rugbybox
/var/lib/rugbybox:rugbybox
/var/lib/rugbybox-updater:rugbybox-updater
/etc/NetworkManager/system-connections:nm-connections
/var/lib/comitup:comitup
/var/lib/systemd/timesync:timesync
/var/log/journal:journal
"
MARK='# rugbybox : partition de données'
CMDLINE=/boot/firmware/cmdline.txt

# Modifie cmdline.txt avec sed, même quand /boot/firmware est en lecture
# seule (c'est le cas tant que la vitre est posée).
set_cmdline() {
  ro=no
  if findmnt -no OPTIONS /boot/firmware | grep -q '^ro'; then
    mount -o remount,rw /boot/firmware
    ro=yes
  fi
  sed -i "$1" "$CMDLINE"
  sync
  [ "$ro" = no ] || mount -o remount,ro /boot/firmware || true
}

donnees() {
  grep -q 'overlayroot=tmpfs' /proc/cmdline && die "overlay actif : lancer d'abord « desactiver »"
  blkid -L rugbydata >/dev/null || die "pas de partition étiquetée rugbydata"
  grep -q "$MARK" /etc/fstab && die "déjà fait (voir /etc/fstab)"

  install -d -m 755 /data
  mountpoint -q /data || mount LABEL=rugbydata /data

  # L'app et l'updater arrêtés : rien ne bouge pendant la copie.
  systemctl stop rugbybox-updater.timer rugbybox.service

  for entry in $PERSISTENT; do
    path=${entry%%:*}
    dir=/data/${entry#*:}
    install -d "$path"
    if [ ! -e "$dir" ]; then
      # -a : propriétaires, droits et liens gardés (current -> releases/…).
      cp -a "$path" "$dir"
      echo "copié : $path -> $dir"
    fi
  done

  cp /etc/fstab /etc/fstab.avant-rugbybox
  {
    echo
    echo "$MARK (deploy/lecture-seule.sh)"
    echo "LABEL=rugbydata  /data  ext4  defaults,noatime  0  2"
    for entry in $PERSISTENT; do
      echo "/data/${entry#*:}  ${entry%%:*}  none  bind,x-systemd.requires-mounts-for=/data  0  0"
    done
  } >> /etc/fstab
  systemctl daemon-reload

  # Le journal garde l'historique d'un démarrage à l'autre (diagnostic
  # après une panne), plafonné pour ménager la carte.
  install -d /etc/systemd/journald.conf.d
  cat > /etc/systemd/journald.conf.d/rugbybox.conf <<'EOF'
# rugbybox : journal gardé sur /data, plafonné.
[Journal]
Storage=persistent
SystemMaxUse=64M
EOF

  echo "Fait. Redémarrer (sudo reboot), vérifier, puis « activer »."
}

activer() {
  grep -q "$MARK" /etc/fstab || die "lancer d'abord « donnees »"
  mountpoint -q /data || die "/data n'est pas monté"
  for entry in $PERSISTENT; do
    mountpoint -q "${entry%%:*}" || die "${entry%%:*} n'est pas sur /data"
  done
  # Le swap par défaut de Pi OS (« zram+file ») vide le zram dans /var/swap,
  # et son service dépend de systemd-remount-fs, qui échoue sous la vitre :
  # sans ce réglage, pas de zram du tout (vu le 14/12). Le zram seul suffit,
  # et /var/swap (900 Mo) ne sert plus.
  install -d /etc/rpi/swap.conf.d
  cat > /etc/rpi/swap.conf.d/rugbybox.conf <<'EOF'
# rugbybox : zram seul, sans fichier sur la carte (lecture seule).
[Main]
Mechanism=zram
EOF
  rm -f /var/swap
  # Installe overlayroot et ajoute « overlayroot=tmpfs » à cmdline.txt.
  raspi-config nonint do_overlayfs 0
  # Par défaut, overlayroot met aussi /data sous la vitre (en RAM) : tout ce
  # qui y serait écrit serait perdu. recurse=0 limite la vitre à la racine.
  set_cmdline 's/overlayroot=tmpfs[^ ]*/overlayroot=tmpfs:recurse=0/'
  grep -q 'overlayroot=tmpfs:recurse=0' "$CMDLINE" || die "cmdline.txt non modifié"
  echo "Lecture seule activée au prochain démarrage : sudo reboot"
}

desactiver() {
  # raspi-config ne sait pas retirer « :recurse=0 » : on retire le mot entier.
  set_cmdline 's/overlayroot=tmpfs[^ ]* //; s/ overlayroot=tmpfs[^ ]*$//'
  ! grep -q 'overlayroot=' "$CMDLINE" || die "cmdline.txt non modifié"
  echo "Carte de nouveau inscriptible au prochain démarrage : sudo reboot"
  echo "(pour install.sh, apt… ; puis « activer » à nouveau)"
}

case "${1:-}" in
  donnees) donnees ;;
  activer) activer ;;
  desactiver) desactiver ;;
  *) die "usage : sudo sh lecture-seule.sh donnees|activer|desactiver" ;;
esac
