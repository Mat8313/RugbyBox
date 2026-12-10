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
#>
param(
  [string]$PiHost = 'rugby@rugbybox.local',
  [switch]$SkipBuild,
  [switch]$Rollback
)
$ErrorActionPreference = 'Stop'

$repo = Split-Path -Parent $PSScriptRoot
$app = Join-Path $repo 'rugby_box'
$bundle = Join-Path $app 'build\flutter-pi\pi4-64'

function Invoke-Pi([string]$command) {
  ssh $PiHost $command
  if ($LASTEXITCODE -ne 0) { throw "Échec sur le Pi : $command" }
}

if ($Rollback) {
  # L'avant-dernière version (par ordre de nom = ordre de date).
  Invoke-Pi @'
set -e
cd /opt/rugbybox/releases
current=$(basename "$(readlink -f /opt/rugbybox/current)")
previous=$(ls -1 | grep -v -x "$current" | tail -n 1)
[ -n "$previous" ] || { echo "Aucune version précédente"; exit 1; }
ln -sfn "/opt/rugbybox/releases/$previous" /opt/rugbybox/current
sudo systemctl restart rugbybox
echo "Revenu à $previous"
'@
  exit 0
}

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
sudo systemctl restart rugbybox
# sudo : les versions posées par l'updater (root) appartiennent à root.
cd /opt/rugbybox/releases && ls -1 | head -n -3 | xargs -r sudo rm -rf
echo "Version active : $version"
"@
