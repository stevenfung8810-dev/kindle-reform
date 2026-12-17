param(
  [Parameter(Mandatory=$true)]
  [string]$Command,
  [string]$KindleIP = "192.168.1.122"
)

$repoRoot = Split-Path -Parent $PSScriptRoot
$keyPath = Join-Path $repoRoot ".keys\kindle_rsa"
$sshArgs = @(
  "-o", "BatchMode=yes",
  "-o", "StrictHostKeyChecking=no",
  "-o", "HostKeyAlgorithms=+ssh-rsa",
  "-o", "PubkeyAcceptedAlgorithms=+ssh-rsa",
  "-i", $keyPath
)
& ssh @sshArgs "root@$KindleIP" $Command
