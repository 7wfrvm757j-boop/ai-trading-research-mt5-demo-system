#!/usr/bin/env bash
# Re-download the third-party data used by backtests/python (not stored in git).
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p data ../sources
UA="Mozilla/5.0"
for s in EURUSD=X GBPUSD=X JPY=X GC=F ^DJI ^NDX ^GSPC BTC-USD; do
  f=$(echo "$s" | tr -d '^=')
  curl -sf -m 60 -A "$UA" "https://query1.finance.yahoo.com/v8/finance/chart/$s?interval=1h&range=730d" -o "data/yh_${f}_1h.json"
  curl -sf -m 60 -A "$UA" "https://query1.finance.yahoo.com/v8/finance/chart/$s?interval=1d&range=20y" -o "data/yh_${f}_1d.json"
  echo "ok $s"
done
curl -sf -m 60 -A "$UA" https://nfs.faireconomy.media/ff_calendar_thisweek.json -o "../sources/ff_calendar_thisweek_$(date -u +%F).json"
echo "ok ForexFactory calendar"
