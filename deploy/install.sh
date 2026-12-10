#!/bin/sh
# Installation unique sur le Pi, à lancer une fois depuis le dossier
# deploy/ copié sur le Pi :  sudo sh install.sh
#
# Idempotent : on peut le relancer sans risque.
set -eu

if [ "$(id -u)" -ne 0 ]; then
  echo "À lancer avec sudo : sudo sh install.sh" >&2
  exit 1
fi

here=$(dirname "$(readlink -f "$0")")

# 1. Dossiers des versions, à rugby (deploy.ps1 y copie sans sudo).
install -d -o rugby -g rugby /opt/rugbybox /opt/rugbybox/releases

# 2. Le service.
# tr : au cas où le fichier aurait pris des fins de ligne Windows.
tr -d '\r' < "$here/rugbybox.service" > /etc/systemd/system/rugbybox.service
chmod 644 /etc/systemd/system/rugbybox.service
systemctl daemon-reload
systemctl enable rugbybox.service

# 3. Les mises à jour automatiques : l'updater et son timer de 4 h.
#    Binaire posé à côté de ce script (compilé sur le PC), sinon celui de
#    la dernière release GitHub.
install -d -o root -g root /opt/rugbybox/updater
updater=/opt/rugbybox/updater/rugbybox-updater
if [ -f "$here/rugbybox-updater" ]; then
  install -m 755 "$here/rugbybox-updater" "$updater"
else
  curl -fsSL -o "$updater.tmp" \
    https://github.com/Mat8313/RugbyBox/releases/latest/download/rugbybox-updater-arm64
  chmod 755 "$updater.tmp"
  mv "$updater.tmp" "$updater"
fi
for unit in rugbybox-updater.service rugbybox-updater.timer; do
  tr -d '\r' < "$here/$unit" > "/etc/systemd/system/$unit"
  chmod 644 "/etc/systemd/system/$unit"
done
systemctl daemon-reload
systemctl enable --now rugbybox-updater.timer

# 4. La synchro NTP (l'app attend son fichier « synchronized »).
systemctl enable --now systemd-timesyncd.service

# 5. Démarrage silencieux : pas de texte de démarrage, pas de curseur sur
#    l'écran. On ne touche cmdline.txt qu'une fois (marqueur « quiet »).
cmdline=/boot/firmware/cmdline.txt
if [ -f "$cmdline" ] && ! grep -q 'quiet' "$cmdline"; then
  cp "$cmdline" "$cmdline.avant-rugbybox"
  sed -i '1 s/$/ quiet loglevel=3 logo.nologo vt.global_cursor_default=0/' \
    "$cmdline"
  sed -i '1 s/console=tty1/console=tty3/' "$cmdline"
  echo "cmdline.txt modifié (copie : $cmdline.avant-rugbybox)"
fi

echo "Installé. Déployer une version depuis le PC avec deploy.ps1,"
echo "puis : sudo reboot"
