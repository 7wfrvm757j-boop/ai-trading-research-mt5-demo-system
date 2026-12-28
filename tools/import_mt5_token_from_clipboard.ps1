# import_mt5_token_from_clipboard.ps1
# Run ONLY right after you pressed MT5 -> Tools -> Options -> MCP -> Copy (or copied the bare API key).
# Stores the terminal server's Bearer token in the user environment variable MT5_MCP_TOKEN,
# then clears the clipboard. The token is never printed; only its length is shown.
$ErrorActionPreference = 'Stop'
$clip = Get-Clipboard -Raw
if ([string]::IsNullOrWhiteSpace($clip)) { Write-Output 'Clipboard is empty. Press Copy in MT5 MCP settings first.'; exit 2 }
$token = $null
$m = [regex]::Match($clip, '"terminal"\s*:\s*\{.*?"Authorization"\s*:\s*"Bearer\s+([^"]+)"', 'Singleline')
if ($m.Success) { $token = $m.Groups[1].Value }
if (-not $token) {
    $m2 = [regex]::Match($clip, 'Bearer\s+([A-Za-z0-9._\-]+)')
    if ($m2.Success) { $token = $m2.Groups[1].Value }
}
if (-not $token) {
    $t = $clip.Trim()
    if ($t -match '^[A-Za-z0-9._\-]{16,}$') { $token = $t }
}
if (-not $token -or $token -eq '<token>') { Write-Output 'No MT5 MCP token found in clipboard (expected the JSON from MT5 Copy, or the bare key).'; exit 3 }
[Environment]::SetEnvironmentVariable('MT5_MCP_TOKEN', $token, 'User')
Set-Clipboard -Value ' '
Write-Output ('MT5_MCP_TOKEN saved for this Windows user, length ' + $token.Length + '. Clipboard cleared.')
