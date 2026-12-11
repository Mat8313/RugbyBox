# Déploiement sur le Raspberry Pi

| Fichier | Rôle |
|---|---|
| `rugbybox.service` | Service systemd : lance l'app au démarrage, la relance si elle plante, lui donne `/var/lib/rugbybox` (réglages, dernier classement). |
| `run.sh` | Copié dans chaque version : lance flutter-pi avec les bonnes options (`--pixel-ratio 1.5 -r 90`). |
| `install.sh` | À lancer **une fois** sur le Pi (`sudo`) : dossiers, service, updater, synchro NTP, comitup, démarrage silencieux. |
| `deploy.ps1` | Depuis le PC : construit, copie une nouvelle version, bascule, relance. `-Rollback` revient à la précédente. |
| `comitup.conf`, `wifi-callback.sh` | Wi-Fi sans clavier : sans réseau connu, la box diffuse « RugbyBox » et l'app montre la marche à suivre. |
| `rugbybox-updater.service` / `.timer` | Mise à jour automatique chaque nuit vers 4 h depuis les releases GitHub (programme dans `updater/`). |

## Organisation sur le Pi

```
/opt/rugbybox/
├── current -> releases/20261210-221500-ab522ad   (lien symbolique)
└── releases/
    ├── 20261208-…/   (les 3 dernières versions sont gardées)
    └── 20261210-…/   app.so, libflutter_engine.so, icudtl.dat, run.sh…
/opt/rugbybox/updater/rugbybox-updater   (programme de mise à jour)
/usr/local/lib/rugbybox/wifi-callback.sh (prévient l'app des états de comitup)
/run/rugbybox-wifi/state                 (état du Wi-Fi, en mémoire)
/var/lib/rugbybox/
├── reglages.json                 (favori, orientation, parcours fait)
├── classement_270559_2027.json   (dernier classement valide)
├── heartbeat.json                (signal de vie, écrit au premier affichage)
└── logos/<id ESPN>.png           (écussons, téléchargés ou déposés)
/var/lib/rugbybox-updater/
└── mauvaises_versions.txt        (versions qui n'ont pas démarré)
```

## Première installation

Depuis `RugbyBox/` sur le PC :

Tant qu'aucune release n'existe sur GitHub, l'updater est compilé sur le
PC et posé à côté de `install.sh` (sinon `install.sh` télécharge celui de
la dernière release) :

```powershell
cd updater; dart compile exe --target-os linux --target-arch arm64 bin/rugbybox_updater.dart -o ../deploy/rugbybox-updater; cd ..
scp -r deploy rugby@rugbybox.local:~/deploy
ssh -t rugby@rugbybox.local "sudo sh ~/deploy/install.sh"
.\deploy\deploy.ps1
ssh -t rugby@rugbybox.local "sudo reboot"
```

## Au quotidien

```powershell
.\deploy\deploy.ps1                 # construit et installe
ssh rugby@rugbybox.local "journalctl -u rugbybox -f"   # le journal
.\deploy\deploy.ps1 -Rollback       # revient à la version précédente
```

## Wi-Fi (portail captif)

Pour qui reçoit la box : rien à configurer à l'avance. Au démarrage,
comitup essaie les Wi-Fi déjà connus ; sinon :

1. la box diffuse un Wi-Fi ouvert **« RugbyBox »**, et l'écran affiche un
   QR code et la marche à suivre ;
2. on le rejoint avec un téléphone : la page de choix s'ouvre (sinon,
   `http://10.41.0.1`) ;
3. on choisit son Wi-Fi et son mot de passe ; la box s'y connecte, retient
   le réseau, et l'écran revient au rugby.

Le Wi-Fi configuré dans Raspberry Pi Imager reste connu : chez soi, rien
ne change. **Pour essayer le portail** sans déménager la box, débrancher la
box-internet (ou éteindre son Wi-Fi) quelques minutes, puis redémarrer la
box : « RugbyBox » apparaît.

```powershell
ssh rugby@rugbybox.local "cat /run/rugbybox-wifi/state"        # HOTSPOT, CONNECTING ou CONNECTED
ssh rugby@rugbybox.local "journalctl -u comitup -n 50"          # ce qu'a fait comitup
ssh rugby@rugbybox.local "nmcli connection show"                # les Wi-Fi retenus
```

⚠️ Tant que la box est en mode « RugbyBox », elle n'est plus sur le réseau
de la maison : le SSH ne répond plus. Pour la reprendre en main, la
reconnecter par le portail (ou brancher un câble Ethernet).

## Écussons

Les écussons sont des marques des clubs : **jamais dans le dépôt** (public).
La box les cherche dans cet ordre, et garde ceux qu'elle télécharge dans
`/var/lib/rugbybox/logos/` :

1. sur la carte (`/var/lib/rugbybox/logos/<id ESPN>.png`) ;
2. chez ESPN (`a.espncdn.com/i/teamlogos/rugby/teams/500/<id>.png`) ;
3. chez TheSportsDB, pour les 12 équipes qu'ESPN n'a pas
   (`backupLogoUris` dans `rugby_box/lib/core/logos/team_logos.dart`) ;
4. sinon, la pastille aux couleurs du club avec son sigle.

Pour une équipe introuvable en ligne (**Vannes**, id `289337`) : déposer
son écusson en PNG dans `deploy/logos/289337.png` sur le PC (dossier
ignoré par Git), puis :

```powershell
.\deploy\deploy.ps1 -LogosOnly      # copie deploy/logos/*.png sur la box
ssh rugby@rugbybox.local "sudo -n systemctl restart rugbybox"
```

`deploy.ps1` recopie aussi ce dossier à chaque déploiement. L'id ESPN d'un
club : `rugby_box/lib/core/data/espn/espn_team_names.dart`.

## Réglages cachés

Un **appui long** n'importe où sur l'écran ouvre les réglages (équipe
favorite, sens de la box). Ils sont gardés dans `/var/lib/rugbybox/reglages.json`.

**Remise à zéro** (en bas des réglages, toujours confirmée) : réglages
d'origine, parcours du premier démarrage, et Wi-Fi retenus oubliés
(`oublier-wifi.sh`, lancé par `sudo -n` grâce à la règle de
`/etc/sudoers.d/rugbybox`). La box diffuse alors « RugbyBox » : il faut la
reconnecter par le QR code. Les écussons et le dernier classement restent.

## Mises à jour automatiques (OTA)

Publier une version, depuis `RugbyBox/` :

```powershell
git tag v2026.12.11
git push RugbyBox v2026.12.11
```

GitHub Actions (`.github/workflows/release.yml`) lance les tests, construit
l'app pour le Pi et l'updater, et publie une release avec
`rugbybox-arm64.tar.gz` et son empreinte SHA-256. La nuit suivante, chaque
box :

1. lit la dernière release (`api.github.com`, sans jeton) ; rien à faire si
   c'est déjà la version active ;
2. télécharge l'archive, vérifie l'empreinte, la déballe dans
   `releases/<tag>` à côté de la version active ;
3. bascule `current` d'un seul coup et relance l'app ;
4. attend le signal de vie (`heartbeat.json`) 90 s. Sans lui : retour à la
   version précédente, et ce tag n'est plus jamais retenté.

```powershell
ssh rugby@rugbybox.local "systemctl list-timers rugbybox-updater"   # prochain passage
ssh -t rugby@rugbybox.local "sudo systemctl start rugbybox-updater"    # tout de suite
ssh rugby@rugbybox.local "journalctl -u rugbybox-updater"           # ce qu'il a fait
```

### Avec `deploy.ps1`

Une version posée à la main (dossier `20261210-…`, pas un tag `v…`)
**suspend les mises à jour** : l'updater la laisse en place chaque nuit,
pour qu'un essai en cours ne disparaisse pas à 4 h. Pour revenir aux
releases :

```powershell
ssh -t rugby@rugbybox.local "sudo /opt/rugbybox/updater/rugbybox-updater --force"
```

Il installe la dernière release ; la version manuelle reste à côté (une
seule précédente est gardée), et les nuits suivantes reprennent normalement.
**Avant d'offrir la box**, vérifier que la version active est bien une
release : `readlink /opt/rugbybox/current` doit finir par `v…`.
