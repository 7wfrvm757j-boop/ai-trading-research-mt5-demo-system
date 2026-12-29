# Starts the AURELIA control room in the background, if it is not running, and opens the page. ASCII only.
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$up = $false
try { $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 3 'http://127.0.0.1:8788/api/state'; $up = $r.StatusCode -eq 200 } catch { }
if (-not $up) { Start-Process -FilePath 'node' -ArgumentList ('"' + (Join-Path $here 'start.mjs') + '"') -WorkingDirectory $here -WindowStyle Hidden; Start-Sleep -Seconds 4 }
Start-Process 'http://127.0.0.1:8788'
