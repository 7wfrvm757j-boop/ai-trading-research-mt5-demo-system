# Starts the XAUUSD terminal (local only, sends no orders) and opens it in the browser.
# Usage: powershell -ExecutionPolicy Bypass -File tools\start_xau_terminal.ps1 [-NoBrowser]
param([switch]$NoBrowser)
$dir = 'C:\AI-Workspace\AI-DEVELOPMENT-STUDIO\xau-terminal'
$url = 'http://127.0.0.1:8787'
function Test-Terminal { try { (Invoke-WebRequest -Uri "$url/api/state" -UseBasicParsing -TimeoutSec 3).StatusCode -eq 200 } catch { $false } }
if (-not (Test-Terminal)) {
  Start-Process -FilePath 'node' -ArgumentList "`"$dir\start.mjs`"" -WorkingDirectory $dir -WindowStyle Hidden
  for ($i = 0; $i -lt 20 -and -not (Test-Terminal); $i++) { Start-Sleep -Milliseconds 500 }
}
if (Test-Terminal) { "Terminal ishlayapti: $url" } else { "Terminal ishga tushmadi, $dir\data\supervisor.log faylini ko'ring"; exit 1 }
if (-not $NoBrowser) { Start-Process $url }
