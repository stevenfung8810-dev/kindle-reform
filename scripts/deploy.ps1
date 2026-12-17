param(
  [string]$KindleIP = "192.168.1.122",
  [switch]$Run
)

$ErrorActionPreference = "Stop"
$scriptPath = Join-Path $PSScriptRoot "..\src\os.sh"
$content = Get-Content -Path $scriptPath -Raw

Write-Host "Deploying src/os.sh to root@${KindleIP}:/mnt/us/modern_os/os.sh ..."
$content | ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa "root@$KindleIP" "mkdir -p /mnt/us/modern_os && tr -d '\r' > /mnt/us/modern_os/os.sh && chmod +x /mnt/us/modern_os/os.sh && sh -n /mnt/us/modern_os/os.sh && echo DEPLOY_AND_SYNTAX_OK"

if ($Run) {
  Write-Host "Launching Modern OS on Kindle 3..."
  ssh -t -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa "root@$KindleIP" "/mnt/us/modern_os/os.sh"
}
