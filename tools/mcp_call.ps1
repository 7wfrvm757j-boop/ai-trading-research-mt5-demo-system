# mcp_call.ps1 - minimal MCP (streamable HTTP) client for the local MetaTrader 5 MCP servers.
# The Bearer token is read from .mcp.json (or the MT5_MCP_TOKEN user variable) and is
# never printed: it is also scrubbed from every output line.
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\mcp_call.ps1 -Info
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\mcp_call.ps1 -List
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\mcp_call.ps1 -Tool get_time_information
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\mcp_call.ps1 -Tool get_chart_history -ArgsFile args.json
param(
    [string]$Tool = '',
    [string]$ArgsFile = '',
    [string]$Server = 'terminal',
    [switch]$List,
    [switch]$Info,
    [int]$TimeoutSec = 600
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$cfgPath = Join-Path $root '.mcp.json'

$url = $null; $auth = $null
if (Test-Path $cfgPath) {
    $cfg = Get-Content -Raw -Path $cfgPath | ConvertFrom-Json
    $srv = $cfg.mcpServers.$Server
    if ($srv) { $url = $srv.url; $auth = $srv.headers.Authorization }
}
if (-not $auth) {
    $t = [Environment]::GetEnvironmentVariable('MT5_MCP_TOKEN', 'User')
    if ($t) { $auth = 'Bearer ' + $t }
}
if (-not $url) {
    if ($Server -eq 'metaeditor') { $url = 'http://127.0.0.1:22345/mcp' } else { $url = 'http://127.0.0.1:22346/mcp' }
}
$secret = ''
if ($auth) { $secret = ($auth -replace '^Bearer\s+', '') }

function Hide-Secret([string]$s) {
    if ($secret.Length -ge 6) { return $s.Replace($secret, '<hidden>') }
    return $s
}

if ($Info) {
    $names = @()
    if ($cfg) { $names = @($cfg.mcpServers.PSObject.Properties.Name) }
    'config file : ' + (Test-Path $cfgPath)
    'servers     : ' + ($names -join ', ')
    'server/url  : ' + $Server + ' ' + $url
    'auth header : ' + ($(if ($auth) { 'present (Bearer, length ' + $secret.Length + ')' } else { 'MISSING' }))
    exit 0
}
if (-not $auth) { Write-Output 'ERROR: no token found in .mcp.json or MT5_MCP_TOKEN'; exit 2 }

$script:sid = $null
$script:nextId = 1

function Send-Rpc([string]$method, $params, [bool]$notify = $false) {
    $body = @{ jsonrpc = '2.0'; method = $method }
    if ($null -ne $params) { $body.params = $params }
    if (-not $notify) { $body.id = $script:nextId; $script:nextId++ }
    $json = $body | ConvertTo-Json -Depth 50 -Compress
    $headers = @{ Authorization = $auth; Accept = 'application/json, text/event-stream' }
    if ($script:sid) { $headers['Mcp-Session-Id'] = $script:sid }
    $bytes = [Text.Encoding]::UTF8.GetBytes($json)
    try {
        $r = Invoke-WebRequest -Uri $url -Method Post -Body $bytes -ContentType 'application/json; charset=utf-8' -Headers $headers -UseBasicParsing -TimeoutSec $TimeoutSec
    } catch {
        $code = ''
        if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        throw ('HTTP error ' + $code + ' on ' + $method + ': ' + (Hide-Secret $_.Exception.Message))
    }
    if ($r.Headers['Mcp-Session-Id']) { $script:sid = $r.Headers['Mcp-Session-Id'] }
    if ($notify) { return $null }
    $ms = New-Object IO.MemoryStream
    $r.RawContentStream.Position = 0
    $r.RawContentStream.CopyTo($ms)
    $text = [Text.Encoding]::UTF8.GetString($ms.ToArray())
    $ctype = '' + $r.Headers['Content-Type']
    if ($ctype -match 'event-stream') {
        $payload = $null
        foreach ($line in ($text -split "`n")) {
            if ($line.StartsWith('data:')) {
                $d = $line.Substring(5).Trim()
                if ($d) { $payload = $d }
            }
        }
        $text = $payload
    }
    if (-not $text) { return $null }
    return ($text | ConvertFrom-Json)
}

try {
    $init = Send-Rpc 'initialize' @{ protocolVersion = '2025-06-18'; capabilities = @{}; clientInfo = @{ name = 'tai-mcp-call'; version = '0.1' } }
    Send-Rpc 'notifications/initialized' $null $true | Out-Null
    if ($List) {
        $res = Send-Rpc 'tools/list' @{}
        foreach ($t in $res.result.tools) {
            $desc = ('' + $t.description) -replace '\s+', ' '
            if ($desc.Length -gt 140) { $desc = $desc.Substring(0, 140) + '...' }
            Write-Output ($t.name + ' | ' + $desc)
        }
        exit 0
    }
    if (-not $Tool) { Write-Output ('server: ' + $init.result.serverInfo.name + ' ' + $init.result.serverInfo.version); exit 0 }
    $toolArgs = @{}
    if ($ArgsFile) { $toolArgs = Get-Content -Raw -Path $ArgsFile | ConvertFrom-Json }
    $res = Send-Rpc 'tools/call' @{ name = $Tool; arguments = $toolArgs }
    if ($res.error) { Write-Output (Hide-Secret ('RPC ERROR: ' + ($res.error | ConvertTo-Json -Depth 10 -Compress))); exit 1 }
    if ($res.result.isError) { Write-Output 'TOOL ERROR:' }
    foreach ($c in $res.result.content) {
        if ($c.type -eq 'text') { Write-Output (Hide-Secret $c.text) } else { Write-Output ('[' + $c.type + ' content]') }
    }
    if ($res.result.structuredContent -and -not $res.result.content) {
        Write-Output (Hide-Secret ($res.result.structuredContent | ConvertTo-Json -Depth 30))
    }
} catch {
    Write-Output (Hide-Secret ('ERROR: ' + $_.Exception.Message))
    exit 1
}
