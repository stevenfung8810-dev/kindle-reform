param(
  [string]$KindleIP = "192.168.1.122",
  [switch]$Run
)

$ErrorActionPreference = "Stop"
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
  $text = Get-Content -Path $LocalPath -Raw
  $cmd = "tr -d '\r' > $RemotePath"
  if ($Executable) { $cmd += " && chmod +x $RemotePath" }
  if ($CheckSyntax) { $cmd += " && sh -n $RemotePath" }
  $text | & ssh @sshArgs "root@$KindleIP" $cmd
  if ($LASTEXITCODE -ne 0) { throw "Failed deploying $RemotePath" }
}

Write-Host "Preparing directories on Kindle ($KindleIP)..."
& ssh @sshArgs "root@$KindleIP" "mkdir -p /mnt/us/modern_os /mnt/us/books /mnt/us/extensions/modern_os"

Write-Host "Deploying Modern OS v0.4 + safe_run.sh + KUAL launcher + sample book..."
Send-File (Join-Path $repoRoot "src\safe_run.sh") "/mnt/us/modern_os/safe_run.sh" -Executable -CheckSyntax
Send-File (Join-Path $repoRoot "src\os.sh") "/mnt/us/modern_os/os.sh" -Executable -CheckSyntax
Send-File (Join-Path $repoRoot "extensions\modern_os\config.xml") "/mnt/us/extensions/modern_os/config.xml"
Send-File (Join-Path $repoRoot "extensions\modern_os\menu.json") "/mnt/us/extensions/modern_os/menu.json"
$sampleBook = Join-Path $repoRoot "books\01_Welcome_to_Modern_OS.txt"
if (Test-Path $sampleBook) {
  Send-File $sampleBook "/mnt/us/books/01_Welcome_to_Modern_OS.txt"
}
Write-Host "DEPLOY_M2_OK"

if ($Run) {
  Write-Host "Launching Modern OS v0.4 via safe_run.sh..."
  & ssh -t @sshArgs "root@$KindleIP" "/mnt/us/modern_os/safe_run.sh"
}
