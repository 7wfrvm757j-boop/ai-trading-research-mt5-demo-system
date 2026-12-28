# daily_xau_report.ps1 - daily XAUUSD report from the TAI EA journal and MT5 logs (read-only).
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\daily_xau_report.ps1 [-Day 2026.12.28] [-Magic 2026006]
# -Day is the SERVER date (MetaQuotes-Demo: UTC+2, UTC+3 in summer). Default: last day that has a DAILY_SUMMARY,
# otherwise today's server date. Writes daily_reports\xau_<day>.md next to tools\ and prints it.
# Never prints login numbers or IP addresses.
param([string]$Day = '', [long]$Magic = 2026006)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
# terminal data folder: the 32-hex-named folder that has an MQL5 directory (no machine-specific id in the repo)
$term = Get-ChildItem (Join-Path $env:APPDATA 'MetaQuotes\Terminal') -Directory | Where-Object { $_.Name -match '^[0-9A-F]{32}$' -and (Test-Path (Join-Path $_.FullName 'MQL5')) } | Sort-Object LastWriteTime | Select-Object -Last 1 -ExpandProperty FullName
$journal = Join-Path $env:APPDATA ('MetaQuotes\Terminal\Common\Files\TAI_journal_' + $Magic + '.csv')
function Hide-Ids([string]$s) { return (($s -replace "'\d{4,}'", "'<login>'") -replace '\b\d{1,3}(\.\d{1,3}){3}\b', '<ip>') }

$rows = @()
if (Test-Path $journal) {
    $rows = Get-Content $journal | Select-Object -Skip 1 | ForEach-Object {
        $c = $_ -split ';', 6
        if ($c.Count -ge 6) { [pscustomobject]@{ time = $c[0]; ev = $c[1]; spread = $c[3]; equity = $c[4]; d = $c[5] } }
    }
}
if (-not $Day) {
    $ds = $rows | Where-Object { $_.ev -eq 'DAILY_SUMMARY' } | Select-Object -Last 1
    if ($ds -and $ds.d -match 'day=(\d{4}\.\d{2}\.\d{2})') { $Day = $Matches[1] }
    else { $Day = [DateTime]::UtcNow.AddHours(2).ToString('yyyy.MM.dd') }
}
$dayRows = @($rows | Where-Object { $_.time.StartsWith($Day) })
$summary = $rows | Where-Object { $_.ev -eq 'DAILY_SUMMARY' -and $_.d -match ('day=' + [regex]::Escape($Day)) } | Select-Object -Last 1

$out = New-Object System.Collections.Generic.List[string]
$out.Add('# XAUUSD kunlik hisobot - server sanasi ' + $Day)
$out.Add('')
$out.Add('*Avtomatik: tools/daily_xau_report.ps1. Manba: TAI EA jurnali (magic ' + $Magic + ') va MT5 loglari. Faqat DEMO.*')
$out.Add('')
$out.Add('- MT5 terminal hozir ishlayaptimi: ' + [bool](Get-Process terminal64 -ErrorAction SilentlyContinue) + ' (hisobot vaqti ' + [DateTime]::UtcNow.ToString('yyyy-MM-dd HH:mm') + ' UTC)')
$init = $rows | Where-Object { $_.ev -eq 'INIT' } | Select-Object -Last 1
if ($init) { $out.Add('- Oxirgi ishga tushish: ' + $init.time + ' - ' + $init.d) }
$hb = $dayRows | Where-Object { $_.ev -eq 'HEARTBEAT' }
$out.Add('- HEARTBEAT (M15 bar) soni: ' + @($hb).Count + ($(if (@($hb).Count) { ' ; oxirgisi ' + ($hb | Select-Object -Last 1).time + ' ' + ($hb | Select-Object -Last 1).d } else { '' })))
if ($summary) { $out.Add('- DAILY_SUMMARY: ' + $summary.d) } else { $out.Add('- DAILY_SUMMARY: hali yozilmagan (keyingi kun birinchi tickida yoziladi)') }
$out.Add('')
$out.Add('## Hodisalar')
$groups = $dayRows | Group-Object ev | Sort-Object Name
foreach ($g in $groups) { $out.Add('- ' + $g.Name + ': ' + $g.Count) }
if (-not $groups) { $out.Add('- (bu kunda jurnal yozuvi yo''q)') }
$out.Add('')
$out.Add('## Signallar, qog''oz va real savdolar')
$tr = $dayRows | Where-Object { $_.ev -match '^(SIGNAL|PAPER_ENTRY|PAPER_EXIT|ENTRY|ENTRY_FAILED|DEAL_IN|EXIT|SKIP|SKIP_LOT|RECOVERED_POSITION|RECOVERED_PAPER)$' }
foreach ($x in $tr) { $out.Add('- ' + $x.time + ' **' + $x.ev + '** ' + $x.d) }
if (-not $tr) { $out.Add('- Signal yo''q -> NO TRADE.') }
$out.Add('')
$out.Add('## Xatolar va ogohlantirishlar')
$err = @($dayRows | Where-Object { $_.ev -match 'FAILED|ERROR|WARNING|CONNECTION_LOST|CONNECTION_RESTORED|HALT|AUTOTRADE_BLOCKED|EMERGENCY' })
foreach ($x in $err) { $out.Add('- jurnal ' + $x.time + ' ' + $x.ev + ' ' + $x.d) }
foreach ($dir in @((Join-Path $term 'MQL5\Logs'), (Join-Path $term 'logs'))) {
    Get-ChildItem $dir -Filter '20*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 2 | ForEach-Object {
        Get-Content $_.FullName -Encoding Unicode | Where-Object { $_ -match 'TAI|Trades|Experts|Network' -and $_ -match 'error|failed|cannot|invalid|rejected|disconnected|no connection' -and $_ -notmatch 'MQL5.community|Virtual Hosting|MQL5 Market' } |
            Select-Object -Last 15 | ForEach-Object { $out.Add('- ' + (Split-Path $dir -Leaf) + ' log: ' + (Hide-Ids $_)) }
    }
}
if ($out[$out.Count - 1] -eq '## Xatolar va ogohlantirishlar') { $out.Add('- Xato topilmadi.') }
$out.Add('')
$out.Add('## Boshidan beri qog''oz natijasi (forward)')
$px = @($rows | Where-Object { $_.ev -eq 'PAPER_EXIT' })
if ($px.Count) {
    $R = $px | ForEach-Object { if ($_.d -match 'R=(-?[\d.]+)') { [double]$Matches[1] } }
    $usd = $px | ForEach-Object { if ($_.d -match 'usd=(-?[\d.]+)') { [double]$Matches[1] } }
    $gw = ($usd | Where-Object { $_ -gt 0 } | Measure-Object -Sum).Sum; $gl = -($usd | Where-Object { $_ -lt 0 } | Measure-Object -Sum).Sum
    $pf = 'n/a'; if ($gl -gt 0) { $pf = [math]::Round($gw / $gl, 2) }
    $out.Add(('- Yopilgan qog''oz savdolar: {0} ; jami {1:N2} R ; o''rtacha {2:N3} R ; PF {3} ; {4:N2} USD' -f $px.Count, ($R | Measure-Object -Sum).Sum, ($R | Measure-Object -Average).Average, $pf, ($usd | Measure-Object -Sum).Sum))
    $out.Add('- Qabul uchun kerak: kamida 100 savdo va 4 hafta; backtest bilan statistik moslik.')
} else { $out.Add('- Hali yopilgan qog''oz savdo yo''q.') }
$dir = Join-Path $root 'daily_reports'
New-Item -ItemType Directory -Force $dir | Out-Null
$file = Join-Path $dir ('xau_' + $Day.Replace('.', '-') + '.md')
[IO.File]::WriteAllLines($file, $out, (New-Object Text.UTF8Encoding($false)))
$out
