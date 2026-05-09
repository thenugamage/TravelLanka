# TravelLanka Dev Startup
# Run this ONCE instead of 'docker compose up'
# Opens the location server in its own console + starts Docker backend.

$root = Split-Path -Parent $MyInvocation.MyCommand.Path

# Kill any stale location server already holding port 8001
$stale = Get-NetTCPConnection -LocalPort 8001 -ErrorAction SilentlyContinue |
         Select-Object -ExpandProperty OwningProcess -Unique
if ($stale) {
    $stale | ForEach-Object { Stop-Process -Id $_ -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Milliseconds 500
    Write-Host "Stopped stale process on port 8001" -ForegroundColor Yellow
}

# Start location server in a visible console window (so you can see its logs)
Start-Process "cmd" `
    -ArgumentList "/k title TravelLanka Location Server && python `"$root\tools\location_server.py`"" `
    -WorkingDirectory $root

Write-Host "Location server started  ->  http://localhost:8001/location" -ForegroundColor Green
Write-Host "Emulator accesses it at  ->  http://10.0.2.2:8001/location"  -ForegroundColor Cyan
Write-Host ""

# Start Docker backend
Set-Location "$root\backend"
docker compose up
