param(
  [string]$KindleIP = "192.168.1.122"
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$stamp = Get-Date -Format "yyyyMMdd"
$outDir = Join-Path $repo "backups\baseline_$stamp"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

$kssh = Join-Path $PSScriptRoot "kssh.ps1"

Write-Host "Collecting Kindle 3 baseline telemetry into $outDir ..."
$cmd = @'
echo "=== DATE ==="
date
echo "=== UNAME ==="
uname -a
echo "=== MOUNT ==="
mount
echo "=== DF ==="
df -h
echo "=== PARTITIONS ==="
cat /proc/partitions
echo "=== FREE ==="
free -m
echo "=== BATTERY ==="
gasgauge-info -s 2>/dev/null || true
echo "=== INPUTS ==="
cat /proc/bus/input/devices
echo "=== MNT_US ==="
ls -la /mnt/us
echo "=== EXTENSIONS ==="
ls -la /mnt/us/extensions 2>/dev/null || true
echo "=== DOCUMENTS ==="
ls -la /mnt/us/documents 2>/dev/null || true
'@
$cmd = $cmd.Replace("`r`n", "`n")
& $kssh -KindleIP $KindleIP -Command $cmd | Set-Content -Path (Join-Path $outDir "system_baseline.txt") -Encoding UTF8

& $kssh -KindleIP $KindleIP -Command "cat /mnt/us/usbnet/etc/config" | Set-Content -Path (Join-Path $outDir "usbnet_config.bak") -Encoding UTF8

Write-Host "BACKUP_DONE"
Get-ChildItem -Path $outDir | Select-Object Name, Length
