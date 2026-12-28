"""Run every candidate strategy on every instrument and write a dated report.
Usage: python3 run_all.py  (from backtests/python)"""
from __future__ import annotations
import datetime as dt
from pathlib import Path
import pandas as pd
from engine import COST, load, resample, simulate, metrics, split
from strategies import STRATEGIES

OUT = Path(__file__).resolve().parents[1]
SYMBOLS = ["EURUSD", "GBPUSD", "USDJPY", "XAUUSD", "US30", "NAS100", "US500", "BTCUSD"]
SKIP = {("S02_Asian_breakout", s) for s in ("US30", "NAS100", "US500")}  # no Asian-session bars in cash-index data


def main():
    rows, all_trades = [], []
    for name, (fn, tf) in STRATEGIES.items():
        for sym in SYMBOLS:
            if (name, sym) in SKIP:
                continue
            base = load(sym, "1d" if tf == "1d" else "1h")
            df = resample(base, "4h") if tf == "4h" else base
            cost_frac = COST[sym] / base.close.iat[-1]   # cost scaled to today's price level
            trades = simulate(df, fn(df), cost_frac)
            tr, va, oos, a, b = split(trades, df.index[0], df.index[-1])
            for part, tt in (("ALL", trades), ("TRAIN", tr), ("VALID", va), ("OOS", oos)):
                m = metrics(tt)
                m.update(strategy=name, symbol=sym, tf=tf, part=part,
                         start=str(df.index[0].date()), end=str(df.index[-1].date()),
                         split_a=str(a.date()), split_b=str(b.date()))
                rows.append(m)
            for t in trades:
                all_trades.append(dict(strategy=name, symbol=sym, side=t.side, t_in=t.t_in, t_out=t.t_out,
                                       entry=t.entry, exit=t.exit, r_gross=t.r_gross, r_net=t.r_net, reason=t.reason))
    res = pd.DataFrame(rows)
    stamp = dt.date.today().isoformat()
    res.to_csv(OUT / f"results_{stamp}.csv", index=False)
    pd.DataFrame(all_trades).to_csv(OUT / f"trades_{stamp}.csv", index=False)
    cols = ["strategy", "symbol", "part", "trades", "win_rate", "profit_factor", "expectancy_R",
            "expectancy_R_gross", "p_value", "net_pct", "max_dd_pct", "sharpe", "max_consec_losses"]
    with pd.option_context("display.width", 250, "display.max_rows", 500, "display.float_format", "{:.3f}".format):
        print(res[res.part.isin(["ALL", "OOS"])][cols].to_string(index=False))
    return res


if __name__ == "__main__":
    main()
