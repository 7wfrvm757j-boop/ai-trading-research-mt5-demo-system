"""Candidate strategy signal generators (v0.1, 2026-12-27).

Every rule here is FIXED IN ADVANCE from the source material (see strategies/*.md).
No parameter was optimised on the data. Where a source leaves a rule undefined
(e.g. no take-profit), the default chosen is written in the docstring and the
strategy card, and is not tuned afterwards.
All signals use only information available at the close of bar i.
"""
from __future__ import annotations
import numpy as np
import pandas as pd
from engine import Order, atr, ema, rsi


def s01_ema_rsi_pullback(df: pd.DataFrame) -> list[Order]:
    """S01 — EMA50/EMA200 trend + RSI pullback (operationalises tradingversehub
    'EMA 200, EMA 50, RSI, structure' workflow). Long: EMA50>EMA200, close>EMA200,
    RSI(14) crosses up through 40. SL = 1.5 ATR(14). TP = 2R. Mirror for shorts."""
    e50, e200, r, a = ema(df.close, 50), ema(df.close, 200), rsi(df.close), atr(df)
    c = df.close.to_numpy()
    out = []
    for i in range(201, len(df)):
        if np.isnan(r.iat[i - 1]) or np.isnan(r.iat[i]):
            continue
        risk = 1.5 * a.iat[i]
        if e50.iat[i] > e200.iat[i] and c[i] > e200.iat[i] and r.iat[i - 1] < 40 <= r.iat[i]:
            out.append(Order(i, +1, c[i] - risk, c[i] + 2 * risk, tag="S01"))
        elif e50.iat[i] < e200.iat[i] and c[i] < e200.iat[i] and r.iat[i - 1] > 60 >= r.iat[i]:
            out.append(Order(i, -1, c[i] + risk, c[i] - 2 * risk, tag="S01"))
    return out


def s02_asian_breakout(df: pd.DataFrame, rr: float = 1.5) -> list[Order]:
    """S02 — Asian range (00:00-07:00 UTC) breakout, 07:00-11:00 UTC, on H1 closes.
    Range must be 0.15-0.60 x D1 ATR(14). Buffer 0.1 x H1 ATR. SL = opposite side,
    TP = 1.5R, time stop at 20:00 UTC. One trade per day. Same rules as the MQL5 EA."""
    a = atr(df)
    d1 = df.resample("1D").agg({"high": "max", "low": "min", "close": "last"}).dropna()
    d1["open"] = d1.close.shift()
    d1atr = atr(d1.assign(open=d1.close)).shift(1)        # yesterday's ATR
    out, done = [], set()
    hrs = df.index.hour
    for i in range(30, len(df)):
        t = df.index[i]
        if not (7 <= hrs[i] < 11):
            continue
        day = t.normalize()
        if day in done or day not in d1atr.index or np.isnan(d1atr.loc[day]):
            continue
        rng = df.loc[(df.index >= day) & (df.index < day + pd.Timedelta(hours=7))]
        if len(rng) < 6:
            continue
        hi, lo = rng.high.max(), rng.low.min()
        width = hi - lo
        if not (0.15 * d1atr.loc[day] <= width <= 0.60 * d1atr.loc[day]):
            continue
        c, buf = df.close.iat[i], 0.1 * a.iat[i]
        bars_left = max(1, 20 - hrs[i])
        if c > hi + buf:
            out.append(Order(i, +1, lo, c + rr * (c - lo), max_bars=bars_left, tag="S02")); done.add(day)
        elif c < lo - buf:
            out.append(Order(i, -1, hi, c - rr * (hi - c), max_bars=bars_left, tag="S02")); done.add(day)
    return out


def s03_crt(df: pd.DataFrame, hold: int = 1) -> list[Order]:
    """S03 — Candle Range Theory (propfirmalar_, reel DhcLjl7KcNi), rules verbatim:
    C1 = range. C2 trades below C1 low but CLOSES inside C1 -> long after C2 close.
    SL under C2 wick, TP = C1 high. If C2 closes outside the range: no trade.
    Shorts mirrored. The caption expects the move on C3, so the base variant
    exits at the close of C3 (hold=1) if neither SL nor TP was hit."""
    h, l, c = (df[k].to_numpy() for k in ("high", "low", "close"))
    out = []
    for i in range(1, len(df)):
        h1, l1 = h[i - 1], l[i - 1]
        if l[i] < l1 and l1 < c[i] < h1 and h[i] <= h1:
            out.append(Order(i, +1, l[i], h1, max_bars=hold, tag="S03"))
        elif h[i] > h1 and l1 < c[i] < h1 and l[i] >= l1:
            out.append(Order(i, -1, h[i], l1, max_bars=hold, tag="S03"))
    return out


def _swings(df: pd.DataFrame, k: int = 2):
    """Fractal swings, CONFIRMED k bars later (no look-ahead): returns arrays of
    the last confirmed swing high / low value known at each bar."""
    h, l = df.high.to_numpy(), df.low.to_numpy()
    n = len(df)
    sh = np.full(n, np.nan); sl = np.full(n, np.nan)
    last_h = last_l = np.nan
    for i in range(2 * k, n):
        p = i - k
        if h[p] == h[p - k:p + k + 1].max():
            last_h = h[p]
        if l[p] == l[p - k:p + k + 1].min():
            last_l = l[p]
        sh[i], sl[i] = last_h, last_l
    return sh, sl


def s04_sweep_bos_fvg_fib(df: pd.DataFrame, rr: float = 2.0, window: int = 12, expiry: int = 12) -> list[Order]:
    """S04 — 4-check setup (________jmw, reel Dhahxd6BCe9):
    1 Sweep: a wick takes the last swing low but the bar closes back above it.
    2 BOS: within `window` bars a candle CLOSES above the last swing high.
    3 FVG: the leg sweep->BOS contains a bullish 3-bar gap (low[j+1] > high[j-1]).
    4 Fib: limit entry at the 0.618 retracement of the leg (golden pocket 0.618-0.65).
    SL below the sweep low; TP = 2R (caption gives no target). Mirror for shorts."""
    h, l, c = (df[k].to_numpy() for k in ("high", "low", "close"))
    sh, sl = _swings(df)
    out = []
    n = len(df)
    for s in range(5, n - 1):
        # ---- bullish
        if not np.isnan(sl[s - 1]) and l[s] < sl[s - 1] < c[s]:
            target = sh[s]
            for b in range(s + 1, min(n, s + window)):
                if l[b] < l[s]:
                    break
                if not np.isnan(target) and c[b] > target:
                    leg_lo, leg_hi = l[s], h[s:b + 1].max()
                    fvg = any(l[j + 1] > h[j - 1] for j in range(s + 1, b))
                    if fvg:
                        entry = leg_hi - 0.618 * (leg_hi - leg_lo)
                        stop = leg_lo - 0.05 * (leg_hi - leg_lo)
                        out.append(Order(b, +1, stop, entry + rr * (entry - stop), limit=entry, expiry=expiry, tag="S04"))
                    break
        # ---- bearish
        if not np.isnan(sh[s - 1]) and h[s] > sh[s - 1] > c[s]:
            target = sl[s]
            for b in range(s + 1, min(n, s + window)):
                if h[b] > h[s]:
                    break
                if not np.isnan(target) and c[b] < target:
                    leg_hi, leg_lo = h[s], l[s:b + 1].min()
                    fvg = any(h[j + 1] < l[j - 1] for j in range(s + 1, b))
                    if fvg:
                        entry = leg_lo + 0.618 * (leg_hi - leg_lo)
                        stop = leg_hi + 0.05 * (leg_hi - leg_lo)
                        out.append(Order(b, -1, stop, entry - rr * (stop - entry), limit=entry, expiry=expiry, tag="S04"))
                    break
    return out


def s05_pdhl_sweep_ob(df: pd.DataFrame, rr: float = 2.0) -> list[Order]:
    """S05 — Top-down (rrracademy.uz, reel DhXUffEKNvP): D1 previous-day high/low,
    wait for price to take one of them; lower-TF order block entry, stop under it.
    Operationalised on H1 (M15 history is not available in this dataset):
    after an H1 bar trades below PDL and closes back above it, the first close
    above the high of the last 5 bars is the BOS; the order block = last bearish
    H1 candle before the BOS; limit entry at OB high, SL under OB low, TP 2R,
    valid 8 bars, flat by 20:00 UTC. Shorts mirrored at PDH."""
    o, h, l, c = (df[k].to_numpy() for k in ("open", "high", "low", "close"))
    days = df.index.normalize()
    d = df.groupby(days).agg(high=("high", "max"), low=("low", "min"))
    pdh = d.high.shift(1).reindex(days).to_numpy()
    pdl = d.low.shift(1).reindex(days).to_numpy()
    hrs = df.index.hour
    out, used = [], set()
    n = len(df)
    for s in range(6, n - 1):
        day = days[s]
        if day in used or np.isnan(pdl[s]) or hrs[s] >= 17:
            continue
        for side in (+1, -1):
            swept = (l[s] < pdl[s] < c[s]) if side > 0 else (h[s] > pdh[s] > c[s])
            if not swept:
                continue
            for b in range(s + 1, min(n, s + 8)):
                if days[b] != day:
                    break
                ref = h[b - 5:b].max() if side > 0 else l[b - 5:b].min()
                if (side > 0 and c[b] > ref) or (side < 0 and c[b] < ref):
                    ob = next((j for j in range(b - 1, s - 2, -1)
                               if (side > 0 and c[j] < o[j]) or (side < 0 and c[j] > o[j])), None)
                    if ob is None:
                        break
                    if side > 0:
                        entry, stop = h[ob], l[ob] - 0.1 * (h[ob] - l[ob])
                        tp = entry + rr * (entry - stop)
                    else:
                        entry, stop = l[ob], h[ob] + 0.1 * (h[ob] - l[ob])
                        tp = entry - rr * (stop - entry)
                    out.append(Order(b, side, stop, tp, limit=entry, expiry=8,
                                     max_bars=max(1, 20 - hrs[b]), tag="S05"))
                    used.add(day)
                    break
            if day in used:
                break
    return out


STRATEGIES = {
    "S01_EMA_RSI_pullback": (s01_ema_rsi_pullback, "1h"),
    "S02_Asian_breakout": (s02_asian_breakout, "1h"),
    "S03_CRT_H4": (lambda df: s03_crt(df, 1), "4h"),
    "S03_CRT_D1": (lambda df: s03_crt(df, 1), "1d"),
    "S04_Sweep_BOS_FVG_Fib": (s04_sweep_bos_fvg_fib, "1h"),
    "S05_PDHL_sweep_OB": (s05_pdhl_sweep_ob, "1h"),
}
