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

# 1 bis. Sans mot de passe, rugby peut lancer CES deux commandes, et rien
#    d'autre : relancer l'app (deploy.ps1, par ssh) et oublier le Wi-Fi
#    (remise à zéro depuis l'écran, script posé au point 5). Vérifiée par
#    visudo avant d'être posée : une règle cassée bloquerait sudo tout
#    entier.
rule=$(mktemp)
echo 'rugby ALL=(root) NOPASSWD: /usr/bin/systemctl restart rugbybox, /usr/local/lib/rugbybox/oublier-wifi.sh' > "$rule"
visudo -cf "$rule" >/dev/null
install -m 440 -o root -g root "$rule" /etc/sudoers.d/rugbybox
rm -f "$rule"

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
  # Copie à côté puis rename : le timer peut lancer l'updater pendant la
  # copie, et un fichier à moitié posé (pas encore exécutable) le fait
  # échouer (« Permission denied », vu le 14/12).
  install -m 755 "$here/rugbybox-updater" "$updater.tmp"
  mv "$updater.tmp" "$updater"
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

# 5. Le Wi-Fi sans clavier : comitup (paquet Debian) diffuse le Wi-Fi
#    « RugbyBox » quand aucun réseau connu ne répond, et prévient l'app par
#    wifi-callback.sh. Le Wi-Fi déjà configuré (Raspberry Pi Imager) reste
#    essayé en premier.
if ! dpkg -s comitup >/dev/null 2>&1; then
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y comitup
fi
install -d -o root -g root /usr/local/lib/rugbybox
tr -d '\r' < "$here/wifi-callback.sh" > /usr/local/lib/rugbybox/wifi-callback.sh
# Propriétaire root : comitup lance le script sous son propriétaire.
chown root:root /usr/local/lib/rugbybox/wifi-callback.sh
chmod 755 /usr/local/lib/rugbybox/wifi-callback.sh
# La remise à zéro (sudoers, point 1 bis). Root et non modifiable par
# rugby : sinon la règle sudo donnerait root à n'importe quel contenu.
tr -d '\r' < "$here/oublier-wifi.sh" > /usr/local/lib/rugbybox/oublier-wifi.sh
chown root:root /usr/local/lib/rugbybox/oublier-wifi.sh
chmod 755 /usr/local/lib/rugbybox/oublier-wifi.sh
if [ ! -f /etc/comitup.conf.avant-rugbybox ] && [ -f /etc/comitup.conf ]; then
  cp /etc/comitup.conf /etc/comitup.conf.avant-rugbybox
fi
tr -d '\r' < "$here/comitup.conf" > /etc/comitup.conf
chmod 644 /etc/comitup.conf
# La page du téléphone (portail/) remplace celle de comitup, en français et
# aux couleurs de l'app. Mêmes noms de gabarits et de champs que l'original ;
# une copie de l'original est gardée une fois. Une mise à jour du paquet
# comitup remettrait sa page : relancer install.sh.
portail=$(dirname "$(dpkg -L comitup | grep '/templates/index.html$' | head -n1)")
if [ -d "$portail" ] && [ -d "$here/portail" ]; then
  if [ ! -d "$portail.avant-rugbybox" ]; then
    cp -a "$portail" "$portail.avant-rugbybox"
  fi
  install -d "$portail/css"
  for f in index.html confirm.html connect.html _ballon.html css/portail.css; do
    tr -d '\r' < "$here/portail/$f" > "$portail/$f"
    chmod 644 "$portail/$f"
  done
fi
systemctl enable comitup.service
systemctl restart comitup.service

# 6. Démarrage silencieux : pas de texte de démarrage, pas de curseur sur
#    l'écran. On ne touche cmdline.txt qu'une fois (marqueur « quiet »).
cmdline=/boot/firmware/cmdline.txt
# Une fois la lecture seule posée, /etc/fstab monte /boot/firmware en
# « ro », même après « desactiver » (vu le 14/12) : on la rouvre le temps
# des points 6 et 7.
boot_ro=no
if findmnt -no OPTIONS /boot/firmware | grep -q '^ro'; then
  mount -o remount,rw /boot/firmware
  boot_ro=yes
fi
if [ -f "$cmdline" ] && ! grep -q 'quiet' "$cmdline"; then
  cp "$cmdline" "$cmdline.avant-rugbybox"
  sed -i '1 s/$/ quiet loglevel=3 logo.nologo vt.global_cursor_default=0/' \
    "$cmdline"
  sed -i '1 s/console=tty1/console=tty3/' "$cmdline"
  echo "cmdline.txt modifié (copie : $cmdline.avant-rugbybox)"
fi

# 7. La comptabilité mémoire : le firmware du Pi ajoute
#    « cgroup_disable=memory », et les limites MemoryHigh / MemoryMax de
#    rugbybox.service seraient ignorées. Le dernier mot gagne : on ajoute
#    « cgroup_enable=memory » en fin de ligne.
if [ -f "$cmdline" ] && ! grep -q 'cgroup_enable=memory' "$cmdline"; then
  sed -i '1 s/$/ cgroup_enable=memory/' "$cmdline"
  echo "cmdline.txt : comptabilité mémoire activée"
fi
sync
[ "$boot_ro" = no ] || mount -o remount,ro /boot/firmware || true

echo "Installé. Déployer une version depuis le PC avec deploy.ps1,"
echo "puis : sudo reboot"
