param(
  [string]$KindleIP = "192.168.1.122",
  [switch]$Run
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$keyPath = Join-Path $repoRoot ".keys\kindle_rsa"
$scriptPath = Join-Path $repoRoot "src\os.sh"
$content = Get-Content -Path $scriptPath -Raw

$sshArgs = @(
  "-o", "StrictHostKeyChecking=no",
  "-o", "HostKeyAlgorithms=+ssh-rsa",
  "-o", "PubkeyAcceptedAlgorithms=+ssh-rsa"
)
if (Test-Path $keyPath) {
  $sshArgs += @("-i", $keyPath)
}

Write-Host "Deploying src/os.sh to root@${KindleIP}:/mnt/us/modern_os/os.sh ..."
$content | & ssh @sshArgs "root@$KindleIP" "mkdir -p /mnt/us/modern_os && tr -d '\r' > /mnt/us/modern_os/os.sh && chmod +x /mnt/us/modern_os/os.sh && sh -n /mnt/us/modern_os/os.sh && echo DEPLOY_AND_SYNTAX_OK"

if ($Run) {
  Write-Host "Launching Modern OS on Kindle 3..."
  & ssh -t @sshArgs "root@$KindleIP" "/mnt/us/modern_os/os.sh"
}
