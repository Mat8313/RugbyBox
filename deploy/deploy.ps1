<#
.SYNOPSIS
  Construit l'app pour le Pi et l'installe comme nouvelle version.

.DESCRIPTION
  1. Construit le bundle ARM64 avec flutterpi_tool (sur le PC).
  2. Le copie dans /opt/rugbybox/releases/<version> sur le Pi, avec run.sh.
  3. Fait pointer /opt/rugbybox/current vers cette version et relance le
     service. Garde les 3 dernières versions pour pouvoir revenir en
     arrière (voir -Rollback).

.EXAMPLE
  .\deploy\deploy.ps1
  .\deploy\deploy.ps1 -SkipBuild
  .\deploy\deploy.ps1 -Rollback
  .\deploy\deploy.ps1 -LogosOnly   # seulement les écussons de deploy/logos
#>
param(
  [string]$PiHost = 'rugby@rugbybox.local',
  [switch]$SkipBuild,
  [switch]$Rollback,
  [switch]$LogosOnly
)
$ErrorActionPreference = 'Stop'

$repo = Split-Path -Parent $PSScriptRoot
$app = Join-Path $repo 'rugby_box'
$bundle = Join-Path $app 'build\flutter-pi\pi4-64'

function Invoke-Pi([string]$command) {
  # Le script passe par l'entrée standard (bash -s), pas en argument :
  # PowerShell 5.1 mange les guillemets doubles des arguments des
  # programmes externes. Sans les \r des fins de ligne Windows (bash lirait
  # « set -e\r »), et en UTF-8 pour les accents. PowerShell 5.1 ajoute
  # quand même une marque UTF-8 (BOM) en tête : sed l'enlève sur le Pi.
  $OutputEncoding = [System.Text.UTF8Encoding]::new($false)
  ($command -replace "`r", '') |
    ssh $PiHost 'sed ''1s/^\xEF\xBB\xBF//'' | bash -s'
  if ($LASTEXITCODE -ne 0) { throw "Échec sur le Pi : $command" }
}

if ($Rollback) {
  # La plus récente après l'active, par date (-t) : les noms mélangent
  # « 2026… » (deploy.ps1) et « v… » (releases), leur ordre ne dit rien.
  Invoke-Pi @'
set -e
cd /opt/rugbybox/releases
current=$(basename "$(readlink -f /opt/rugbybox/current)")
previous=$(ls -1t | grep -v -x "$current" | head -n 1)
[ -n "$previous" ] || { echo "Aucune version précédente"; exit 1; }
ln -sfn "/opt/rugbybox/releases/$previous" /opt/rugbybox/current
sudo -n systemctl restart rugbybox
echo "Revenu à $previous"
'@
  exit 0
}

# Écussons déposés à la main (ceux qu'aucune source en ligne n'a, comme
# Vannes) : deploy/logos/<id ESPN>.png, ignoré par Git (marques des clubs,
# dépôt public). La box les lit avant tout téléchargement.
$logos = @(Get-ChildItem (Join-Path $PSScriptRoot 'logos') -Filter '*.png' -ErrorAction SilentlyContinue)
if ($logos.Count -gt 0) {
  Invoke-Pi 'mkdir -p /var/lib/rugbybox/logos'
  Write-Host "Copie de $($logos.Count) écusson(s) sur $PiHost..."
  scp -q @($logos.FullName) "${PiHost}:/var/lib/rugbybox/logos/"
  if ($LASTEXITCODE -ne 0) { throw 'Échec de la copie des écussons (scp)' }
}
if ($LogosOnly) { exit 0 }

if (-not $SkipBuild) {
  Push-Location $app
  try {
    & "$env:LOCALAPPDATA\Pub\Cache\bin\flutterpi_tool.bat" build --arch=arm64 --cpu=pi4 --release
    if ($LASTEXITCODE -ne 0) { throw 'Échec de flutterpi_tool build' }
  } finally { Pop-Location }
}

# Nom de version triable : date, heure, et commit.
$commit = (git -C $repo rev-parse --short HEAD).Trim()
$version = (Get-Date -Format 'yyyyMMdd-HHmmss') + "-$commit"
$target = "/opt/rugbybox/releases/$version"

Copy-Item (Join-Path $PSScriptRoot 'run.sh') (Join-Path $bundle 'run.sh') -Force

Write-Host "Copie de la version $version sur $PiHost..."
scp -r -q $bundle "${PiHost}:$target"
if ($LASTEXITCODE -ne 0) { throw 'Échec de la copie (scp)' }

# run.sh vient de Windows : on enlève d'éventuels \r et on le rend
# exécutable, puis on bascule et on ne garde que les 3 dernières versions.
Invoke-Pi @"
set -e
sed -i 's/\r$//' $target/run.sh
chmod +x $target/run.sh
ln -sfn $target /opt/rugbybox/current
sudo -n systemctl restart rugbybox
# Les 3 plus récentes par date (-t), pas par nom : « 2026… » se trie avant
# « v… », et un tri par nom effacerait la version qu'on vient de poser.
# Sans sudo : l'updater donne ses versions à rugby (chown).
cd /opt/rugbybox/releases && ls -1t | tail -n +4 | xargs -r rm -rf
echo "Version active : $version"
echo "Mises à jour nocturnes suspendues tant qu'elle reste active"
echo "(reprendre : sudo /opt/rugbybox/updater/rugbybox-updater --force)"
"@
