"""TRADING_AI_PROJECT — independent Python backtest engine (v0.1, 2026-12-27).

Purpose: a second, independent check of candidate strategies next to the MT5
Strategy Tester. Conservative by design:
  * signals use CLOSED bars only; market entries fill at the NEXT bar open;
  * if SL and TP are both inside one bar, the SL is assumed to be hit first;
  * a gap through the SL fills at the bar open (worse than SL);
  * on a limit-order fill bar only the SL is checked (never a same-bar TP);
  * a round-trip cost (spread + commission + slippage) is charged on every trade.
Results are in R (multiples of the initial risk); the equity curve compounds a
fixed risk fraction per trade (default 0.25 %).
"""
from __future__ import annotations
import json
from dataclasses import dataclass, field
from pathlib import Path
import numpy as np
import pandas as pd
from scipy import stats

DATA = Path(__file__).resolve().parents[1] / "data"

# Round-trip cost in PRICE units (spread + commission + slippage), deliberately pessimistic
# for a retail ECN/standard account. Verify against the broker spec in MT5 (SYMBOL_SPREAD,
# commission) before trusting any result.
COST = {
    "EURUSD": 0.00015, "GBPUSD": 0.00022, "USDJPY": 0.020, "XAUUSD": 0.45,
    "US30": 4.0, "NAS100": 2.5, "US500": 0.7, "BTCUSD": 40.0,
}
YAHOO = {
    "EURUSD": "EURUSDX", "GBPUSD": "GBPUSDX", "USDJPY": "JPYX", "XAUUSD": "GCF",
    "US30": "DJI", "NAS100": "NDX", "US500": "GSPC", "BTCUSD": "BTC-USD",
}


def load(symbol: str, interval: str = "1h") -> pd.DataFrame:
    raw = json.loads((DATA / f"yh_{YAHOO[symbol]}_{interval}.json").read_text())
    r = raw["chart"]["result"][0]
    q = r["indicators"]["quote"][0]
    df = pd.DataFrame({k: q[k] for k in ("open", "high", "low", "close")},
                      index=pd.to_datetime(r["timestamp"], unit="s", utc=True))
    df = df.dropna()
    df = df[(df.high >= df.low) & (df.high > 0)]
    df = df[~df.index.duplicated(keep="last")].sort_index()
    return df


def resample(df: pd.DataFrame, rule: str) -> pd.DataFrame:
    o = df.resample(rule, label="left", closed="left").agg(
        {"open": "first", "high": "max", "low": "min", "close": "last"})
    return o.dropna()


def atr(df: pd.DataFrame, n: int = 14) -> pd.Series:
    pc = df.close.shift()
    tr = pd.concat([df.high - df.low, (df.high - pc).abs(), (df.low - pc).abs()], axis=1).max(axis=1)
    return tr.ewm(alpha=1 / n, adjust=False).mean()


def ema(s: pd.Series, n: int) -> pd.Series:
    return s.ewm(span=n, adjust=False).mean()


def rsi(s: pd.Series, n: int = 14) -> pd.Series:
    d = s.diff()
    up = d.clip(lower=0).ewm(alpha=1 / n, adjust=False).mean()
    dn = (-d.clip(upper=0)).ewm(alpha=1 / n, adjust=False).mean()
    return 100 - 100 / (1 + up / dn.replace(0, np.nan))


@dataclass
class Order:
    i: int                 # index of the signal bar (closed)
    side: int              # +1 long, -1 short
    sl: float
    tp: float
    limit: float | None = None   # None = market at next open
    expiry: int = 0              # bars a limit order stays valid
    max_bars: int = 10**9        # time stop after fill
    tag: str = ""


@dataclass
class Trade:
    side: int
    t_in: pd.Timestamp
    t_out: pd.Timestamp
    entry: float
    exit: float
    risk: float
    r_gross: float
    r_net: float
    reason: str
    tag: str = ""


def simulate(df: pd.DataFrame, orders: list[Order], cost_frac: float) -> list[Trade]:
    """One position at a time per (symbol, strategy). Orders arriving while a
    position is open or a limit is pending are ignored (no stacking/averaging).
    cost_frac = round-trip cost as a fraction of price (COST[sym] / current price)."""
    o, h, l, c = (df[k].to_numpy() for k in ("open", "high", "low", "close"))
    idx = df.index
    n = len(df)
    trades: list[Trade] = []
    busy_until = -1
    for od in sorted(orders, key=lambda x: x.i):
        if od.i <= busy_until or od.i + 1 >= n:
            continue
        # ---- entry
        j = od.i + 1
        if od.limit is None:
            entry = o[j]
            fill = j
        else:
            fill = None
            for k in range(j, min(n, j + max(1, od.expiry))):
                # invalidated if SL level traded before the limit fills
                if (od.side > 0 and l[k] <= od.sl) or (od.side < 0 and h[k] >= od.sl):
                    if (od.side > 0 and l[k] <= od.limit) or (od.side < 0 and h[k] >= od.limit):
                        fill = k  # filled and stopped in the same bar (worst case)
                    break
                if (od.side > 0 and l[k] <= od.limit) or (od.side < 0 and h[k] >= od.limit):
                    fill = k
                    break
            if fill is None:
                busy_until = min(n - 1, j + max(1, od.expiry) - 1)
                continue
            entry = min(o[fill], od.limit) if od.side > 0 else max(o[fill], od.limit)
        risk = (entry - od.sl) * od.side
        cost = cost_frac * entry
        # pre-declared rule: skip when cost would exceed 1/3 of the risk (stop inside the noise)
        if risk <= 3 * cost or (od.tp - entry) * od.side <= 0:
            busy_until = fill
            continue
        # ---- exit
        exit_px, reason, k = None, "", fill
        for k in range(fill, n):
            first = (k == fill)
            if not first:
                if od.side > 0 and o[k] <= od.sl:
                    exit_px, reason = o[k], "gapSL"; break
                if od.side < 0 and o[k] >= od.sl:
                    exit_px, reason = o[k], "gapSL"; break
            hit_sl = l[k] <= od.sl if od.side > 0 else h[k] >= od.sl
            hit_tp = h[k] >= od.tp if od.side > 0 else l[k] <= od.tp
            if first and od.limit is not None:
                hit_tp = False
            if hit_sl:
                exit_px, reason = od.sl, "SL"; break
            if hit_tp:
                exit_px, reason = od.tp, "TP"; break
            if k - fill + 1 >= od.max_bars:
                exit_px, reason = c[k], "time"; break
        if exit_px is None:
            exit_px, reason, k = c[n - 1], "eod", n - 1
        gross = (exit_px - entry) * od.side
        trades.append(Trade(od.side, idx[fill], idx[k], entry, exit_px, risk,
                            gross / risk, (gross - cost) / risk, reason, od.tag))
        busy_until = k
    return trades


def metrics(trades: list[Trade], risk_frac: float = 0.0025) -> dict:
    if not trades:
        return {"trades": 0}
    r = np.array([t.r_net for t in trades])
    rg = np.array([t.r_gross for t in trades])
    wins, losses = r[r > 0], r[r <= 0]
    eq = np.cumprod(1 + risk_frac * r)
    peak = np.maximum.accumulate(np.concatenate([[1.0], eq]))[1:]
    dd = (peak - eq) / peak
    # longest losing streak
    streak = best = 0
    for x in r:
        streak = streak + 1 if x <= 0 else 0
        best = max(best, streak)
    # daily equity returns for Sharpe
    s = pd.Series(risk_frac * r, index=pd.DatetimeIndex([t.t_out for t in trades]))
    daily = s.groupby(s.index.normalize()).sum()
    span_days = max(1, (trades[-1].t_out - trades[0].t_in).days)
    full = daily.reindex(pd.date_range(daily.index.min(), daily.index.max(), freq="D"), fill_value=0)
    sharpe = full.mean() / full.std() * np.sqrt(365) if full.std() > 0 else np.nan
    t_stat, p_val = stats.ttest_1samp(r, 0.0) if len(r) > 2 else (np.nan, np.nan)
    rng = np.random.default_rng(7)
    boot = rng.choice(r, size=(5000, len(r)), replace=True).mean(axis=1)
    net = eq[-1] - 1
    maxdd = dd.max()
    return {
        "trades": int(len(r)),
        "win_rate": float((r > 0).mean()),
        "avg_win_R": float(wins.mean()) if len(wins) else 0.0,
        "avg_loss_R": float(losses.mean()) if len(losses) else 0.0,
        "profit_factor": float(wins.sum() / -losses.sum()) if losses.sum() < 0 else np.inf,
        "expectancy_R": float(r.mean()),
        "expectancy_R_gross": float(rg.mean()),
        "exp_CI95": (float(np.percentile(boot, 2.5)), float(np.percentile(boot, 97.5))),
        "p_value": float(p_val),
        "net_pct": float(net * 100),
        "max_dd_pct": float(maxdd * 100),
        "recovery": float(net / maxdd) if maxdd > 0 else np.inf,
        "sharpe": float(sharpe),
        "max_consec_losses": int(best),
        "trades_per_month": float(len(r) / span_days * 30.4),
    }


def split(trades: list[Trade], start: pd.Timestamp, end: pd.Timestamp, fr=(0.5, 0.75)):
    """Chronological split: train / validation / out-of-sample by entry time."""
    span = end - start
    a, b = start + span * fr[0], start + span * fr[1]
    return ([t for t in trades if t.t_in < a],
            [t for t in trades if a <= t.t_in < b],
            [t for t in trades if t.t_in >= b], a, b)
