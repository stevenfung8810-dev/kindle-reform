param(
  [string]$KindleIP = "192.168.1.122",
  [switch]$Run
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$repoRoot = Split-Path -Parent $PSScriptRoot
$keyPath = Join-Path $repoRoot ".keys\kindle_rsa"

$sshArgs = @(
  "-o", "StrictHostKeyChecking=no",
  "-o", "HostKeyAlgorithms=+ssh-rsa",
  "-o", "PubkeyAcceptedAlgorithms=+ssh-rsa"
)
if (Test-Path $keyPath) {
  $sshArgs += @("-i", $keyPath)
}

function Send-File {
  param([string]$LocalPath, [string]$RemotePath, [switch]$Executable, [switch]$CheckSyntax)
  $text = Get-Content -Path $LocalPath -Raw -Encoding UTF8
  $cmd = "tr -d '\r' > $RemotePath"
  if ($Executable) { $cmd += " && chmod +x $RemotePath" }
  if ($CheckSyntax) { $cmd += " && sh -n $RemotePath" }
  $text | & ssh @sshArgs "root@$KindleIP" $cmd
  if ($LASTEXITCODE -ne 0) { throw "Failed deploying $RemotePath" }
}

Write-Host "Preparing directories on Kindle ($KindleIP)..."
& ssh @sshArgs "root@$KindleIP" "mkdir -p /mnt/us/modern_os /mnt/us/extensions/modern_os"

Write-Host "Deploying Modern Dashboard v1.0 (safe_run + os + hotkey + KUAL)..."
Send-File (Join-Path $repoRoot "src\safe_run.sh") "/mnt/us/modern_os/safe_run.sh" -Executable -CheckSyntax
Send-File (Join-Path $repoRoot "src\os.sh") "/mnt/us/modern_os/os.sh" -Executable -CheckSyntax
Send-File (Join-Path $repoRoot "src\hotkey.sh") "/mnt/us/modern_os/hotkey.sh" -Executable -CheckSyntax
Send-File (Join-Path $repoRoot "extensions\modern_os\config.xml") "/mnt/us/extensions/modern_os/config.xml"
Send-File (Join-Path $repoRoot "extensions\modern_os\menu.json") "/mnt/us/extensions/modern_os/menu.json"

Write-Host "Restarting Volume Hotkey daemon on Kindle..."
$startCmd = 'if [ -f /tmp/modern_os_hotkey.pid ]; then kill $(cat /tmp/modern_os_hotkey.pid) 2>/dev/null || true; rm -f /tmp/modern_os_hotkey.pid; fi; killall dd 2>/dev/null || true; sh /mnt/us/modern_os/hotkey.sh </dev/null >/dev/null 2>&1 & sleep 1; echo HOTKEY_PID=$(cat /tmp/modern_os_hotkey.pid 2>/dev/null)'
& ssh @sshArgs "root@$KindleIP" $startCmd

Write-Host "DEPLOY_DASHBOARD_V1_OK"

if ($Run) {
  Write-Host "Opening Modern Dashboard v1.0..."
  & ssh -t @sshArgs "root@$KindleIP" "/mnt/us/modern_os/safe_run.sh"
}
