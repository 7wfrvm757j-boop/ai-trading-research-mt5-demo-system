#!/usr/bin/env python3
"""TAI XAUUSD analyst: market structure / S-R / supply-demand / OB / FVG / liquidity -> trade plan + chart PNG.

Analysis only. It never sends orders.

Input (one of):
  --yahoo-dir DIR   gc_15m.json + gc_60m.json from Yahoo chart API (GC=F futures, used as a proxy
                    when MT5 is not reachable; --basis converts to XAUUSD spot)
  --mt5-dir DIR     xau_m15.csv + xau_h1.csv exported by TAI_ExportBars.mq5 (time,open,high,low,close[,spread])
Output: <out>/xau_<stamp>.png, .json, .md
"""
import argparse, json, os, datetime as dt
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle

UTC = dt.timezone.utc

# ----------------------------------------------------------------------------------------- data
def load_yahoo(path):
    r = json.load(open(path))["chart"]["result"][0]
    q = r["indicators"]["quote"][0]
    df = pd.DataFrame({"open": q["open"], "high": q["high"], "low": q["low"], "close": q["close"]},
                      index=pd.to_datetime(r["timestamp"], unit="s", utc=True))
    return df.dropna()

def load_mt5(path, server_utc_offset):
    df = pd.read_csv(path)
    t = pd.to_datetime(df["time"], format="%Y.%m.%d %H:%M") - pd.Timedelta(hours=server_utc_offset)
    df.index = t.dt.tz_localize("UTC")
    return df[["open", "high", "low", "close"]].astype(float)

def resample(df, rule):
    return df.resample(rule, label="left", closed="left").agg(
        {"open": "first", "high": "max", "low": "min", "close": "last"}).dropna()

def atr(df, n=14):
    pc = df["close"].shift()
    tr = pd.concat([df["high"] - df["low"], (df["high"] - pc).abs(), (df["low"] - pc).abs()], axis=1).max(axis=1)
    return tr.ewm(alpha=1 / n, adjust=False).mean()

def ema(s, n):
    return s.ewm(span=n, adjust=False).mean()

# ------------------------------------------------------------------------------------ structure
def pivots(df, n):
    """Fractal swing points confirmed by n bars on each side."""
    hi, lo = df["high"].values, df["low"].values
    out = []
    for i in range(n, len(df) - n):
        if hi[i] == hi[i - n:i + n + 1].max() and (hi[i] > hi[i - n:i]).all():
            out.append((i, df.index[i], "H", hi[i]))
        if lo[i] == lo[i - n:i + n + 1].min() and (lo[i] < lo[i - n:i]).all():
            out.append((i, df.index[i], "L", lo[i]))
    return out

def filter_swings(sw, min_move):
    """Alternate H/L and drop swings smaller than min_move (zig-zag)."""
    res = []
    for s in sorted(sw, key=lambda x: x[0]):
        if res and res[-1][2] == s[2]:
            if (s[2] == "H" and s[3] >= res[-1][3]) or (s[2] == "L" and s[3] <= res[-1][3]):
                res[-1] = s
            continue
        if res and abs(s[3] - res[-1][3]) < min_move:
            continue
        res.append(s)
    return res

def label_structure(sw):
    lab, lastH, lastL = [], None, None
    for s in sw:
        if s[2] == "H":
            lab.append("HH" if lastH is None or s[3] > lastH else "LH"); lastH = s[3]
        else:
            lab.append("HL" if lastL is None or s[3] > lastL else "LL"); lastL = s[3]
    return lab

def trend_of(df, sw, lab):
    c = df["close"].iloc[-1]
    e50, e200 = ema(df["close"], 50).iloc[-1], ema(df["close"], 200).iloc[-1]
    recent = lab[-4:]
    up = sum(x in ("HH", "HL") for x in recent); dn = sum(x in ("LH", "LL") for x in recent)
    score = (1 if c > e50 else -1) + (1 if e50 > e200 else -1) + (1 if up > dn else -1 if dn > up else 0)
    t = "BULLISH" if score >= 2 else "BEARISH" if score <= -2 else "NEUTRAL"
    return t, dict(close=c, ema50=e50, ema200=e200, struct=recent, score=score)

def bos_choch(df, sw, lab):
    """Walk the bars: a close beyond the last confirmed swing = BOS (with trend) or CHoCH (against)."""
    events, state = [], 0
    hi = lo = None; si = 0
    close = df["close"].values
    sw_by_i = sorted(sw, key=lambda x: x[0])
    for i in range(len(df)):
        while si < len(sw_by_i) and sw_by_i[si][0] + 3 <= i:   # swing confirmed 3 bars later
            s = sw_by_i[si]; si += 1
            if s[2] == "H": hi = s
            else: lo = s
        if hi is not None and close[i] > hi[3]:
            events.append((i, df.index[i], "BOS" if state >= 0 else "CHoCH", "up", hi[3], hi[1])); state = 1; hi = None
        elif lo is not None and close[i] < lo[3]:
            events.append((i, df.index[i], "BOS" if state <= 0 else "CHoCH", "down", lo[3], lo[1])); state = -1; lo = None
    return events, state

def fvgs(df, a, min_frac=0.15):
    """3-candle imbalances not yet fully filled."""
    out = []
    h, l = df["high"].values, df["low"].values
    for i in range(2, len(df)):
        if l[i] > h[i - 2] and l[i] - h[i - 2] >= min_frac * a:
            top, bot = l[i], h[i - 2]
            if l[i + 1:].min(initial=np.inf) > bot:
                fill = max(0.0, (top - l[i + 1:].min(initial=top)) / (top - bot)) if i + 1 < len(df) else 0
                out.append(dict(dir="bull", i=i - 1, t=df.index[i - 1], top=top, bot=bot, filled=min(fill, 1)))
        if h[i] < l[i - 2] and l[i - 2] - h[i] >= min_frac * a:
            top, bot = l[i - 2], h[i]
            if h[i + 1:].max(initial=-np.inf) < top:
                fill = max(0.0, (h[i + 1:].max(initial=bot) - bot) / (top - bot)) if i + 1 < len(df) else 0
                out.append(dict(dir="bear", i=i - 1, t=df.index[i - 1], top=top, bot=bot, filled=min(fill, 1)))
    return out

def order_blocks(df, events, a):
    """Last opposite candle before the impulse that produced each BOS/CHoCH; drop mitigated-through blocks."""
    out = []
    o, c, h, l = (df[k].values for k in ("open", "close", "high", "low"))
    for ev in events:
        i, direction = ev[0], ev[3]
        rng = range(i - 1, max(i - 20, 0), -1)
        for j in rng:
            if direction == "up" and c[j] < o[j]:
                top, bot = max(o[j], c[j]) , l[j]
                if top - bot > 2.5 * a: break
                broken = (c[i + 1:] < bot).any()
                if not broken:
                    out.append(dict(dir="bull", i=j, t=df.index[j], top=top, bot=bot, src=ev[2]))
                break
            if direction == "down" and c[j] > o[j]:
                top, bot = h[j], min(o[j], c[j])
                if top - bot > 2.5 * a: break
                broken = (c[i + 1:] > top).any()
                if not broken:
                    out.append(dict(dir="bear", i=j, t=df.index[j], top=top, bot=bot, src=ev[2]))
                break
    return out

def sr_levels(points, tol, price, k=6):
    """Cluster swing prices into horizontal levels; strength = touches."""
    pts = sorted(points)
    clusters = []
    for p in pts:
        if clusters and p - clusters[-1][-1] <= tol: clusters[-1].append(p)
        else: clusters.append([p])
    lv = [dict(price=float(np.mean(c)), touches=len(c)) for c in clusters]
    lv.sort(key=lambda x: abs(x["price"] - price))
    return sorted(lv[:k], key=lambda x: x["price"])

def equal_levels(sw, tol, kind):
    pts = [s for s in sw if s[2] == kind]
    out = []
    for a_ in range(len(pts)):
        for b in range(a_ + 1, len(pts)):
            if abs(pts[a_][3] - pts[b][3]) <= tol:
                out.append(dict(kind=kind, price=max(pts[a_][3], pts[b][3]) if kind == "H" else min(pts[a_][3], pts[b][3]),
                                t1=pts[a_][1], t2=pts[b][1]))
    return out

# ------------------------------------------------------------------------------------------ plan
def build_plan(ctx):
    p, a15, a1 = ctx["price"], ctx["atr15"], ctx["atr1"]
    bias4, bias1 = ctx["h4"]["trend"], ctx["h1"]["trend"]
    spread = ctx["spread"]
    reasons, warn = [], []
    if bias4 == bias1 and bias4 != "NEUTRAL": bias = "BUY" if bias4 == "BULLISH" else "SELL"
    elif bias1 != "NEUTRAL" and bias4 == "NEUTRAL": bias = "BUY" if bias1 == "BULLISH" else "SELL"
    else: bias = "NEUTRAL"

    def clusters(direction):
        raw = []
        for ob in ctx["obs"]:
            if ob["dir"] == direction: raw.append(dict(kind="OB", top=ob["top"], bot=ob["bot"]))
        for g in ctx["fvg"]:
            if g["dir"] == direction and g["filled"] < 0.7: raw.append(dict(kind="FVG", top=g["top"], bot=g["bot"]))
        raw.sort(key=lambda x: x["bot"])
        cl = []
        for z in raw:
            if cl and z["bot"] <= cl[-1]["top"] + 0.3 * a15:
                cl[-1]["top"] = max(cl[-1]["top"], z["top"]); cl[-1]["kinds"].add(z["kind"])
            else:
                cl.append(dict(top=z["top"], bot=z["bot"], kinds={z["kind"]}))
        if direction == "bull": cl = [c for c in cl if c["top"] < p - 0.2 * a15]
        else: cl = [c for c in cl if c["bot"] > p + 0.2 * a15]
        for c in cl:
            mid = (c["top"] + c["bot"]) / 2
            sc = 2 * len(c["kinds"])
            if any(abs(lv["price"] - mid) <= 0.6 * a1 for lv in ctx["sr"]): sc += 2; c["sr"] = True
            liq = [e["price"] for e in ctx["eq"] if e["kind"] == ("L" if direction == "bull" else "H")]
            liq += [v for k, v in ctx["liq_lines"].items() if v and k in (("PDL", "Asia L") if direction == "bull" else ("PDH", "Asia H"))]
            # liquidity resting just before the zone (sweep into the zone)
            if any((direction == "bull" and c["top"] <= x <= c["top"] + 1.0 * a1) or
                   (direction == "bear" and c["bot"] - 1.0 * a1 <= x <= c["bot"]) for x in liq):
                sc += 2; c["liq"] = True
            d = abs(mid - p) / a1
            sc -= max(0.0, d - 1.5)
            c["score"] = sc; c["dist"] = d
        return sorted([c for c in cl if c["dist"] <= 3.0], key=lambda c: -c["score"])

    plans = {}
    for side, direction in (("BUY", "bull"), ("SELL", "bear")):
        zs = clusters(direction)
        if not zs: plans[side] = None; continue
        z = zs[0]; kinds = z["kinds"]
        if z["top"] - z["bot"] > 1.5 * a1:  # too wide: keep the half nearest to price
            if side == "BUY": z["bot"] = z["top"] - 1.5 * a1
            else: z["top"] = z["bot"] + 1.5 * a1
        buf = 0.25 * a15 + spread
        if side == "BUY":
            entry = z["top"] - 0.4 * (z["top"] - z["bot"])
            sl = min(z["bot"] - buf, entry - 1.0 * a15)
            targets = sorted({round(x, 2) for x in ctx["res_targets"] if x > entry + 0.5 * a15})
        else:
            entry = z["bot"] + 0.4 * (z["top"] - z["bot"])
            sl = max(z["top"] + buf, entry + 1.0 * a15)
            targets = sorted({round(x, 2) for x in ctx["sup_targets"] if x < entry - 0.5 * a15}, reverse=True)
        risk = abs(entry - sl)
        sgn = 1 if side == "BUY" else -1
        tps, used = [], set()
        for f in (1.5, 2.5, 4.0):
            floor = entry + sgn * f * risk
            cand = [t for t in targets if sgn * (t - floor) >= 0 and t not in used]
            tp = cand[0] if cand and abs(cand[0] - floor) <= 1.0 * risk else floor
            used.add(tp); tps.append(round(tp, 2))
        rr = [abs(t - entry) / risk for t in tps]
        plans[side] = dict(zone_top=round(z["top"], 2), zone_bot=round(z["bot"], 2), kinds=sorted(kinds),
                           sr_confluence=bool(z.get("sr")), liquidity_before_zone=bool(z.get("liq")),
                           entry=round(entry, 2), sl=round(sl, 2), tp=tps, rr=[round(x, 2) for x in rr],
                           risk_usd_001=round(risk * 1.0, 2), dist_atr1=round(abs(entry - p) / a1, 2),
                           invalid=round(sl, 2))
    return bias, plans

def score_plan(side, plan, ctx, bias):
    if plan is None: return 0, ["zona topilmadi"]
    s, why = 0, []
    t4, t1 = ctx["h4"]["trend"], ctx["h1"]["trend"]
    want = "BULLISH" if side == "BUY" else "BEARISH"
    if t4 == want: s += 20; why.append(f"H4 trend {t4}")
    elif t4 != "NEUTRAL": s -= 20; why.append(f"H4 trendga QARSHI ({t4})")
    if t1 == want: s += 15; why.append(f"H1 trend {t1}")
    elif t1 != "NEUTRAL": s -= 10; why.append(f"H1 trendga qarshi ({t1})")
    last = ctx["m15_events"][-1] if ctx["m15_events"] else None
    if last:
        if (last[3] == "up") == (side == "BUY"):
            s += 15 if last[2] == "CHoCH" else 10; why.append(f"M15 oxirgi {last[2]} {'yuqoriga' if last[3]=='up' else 'pastga'}")
        else:
            why.append(f"M15 oxirgi {last[2]} teskari tomonga")
    if "OB" in plan["kinds"] and "FVG" in plan["kinds"]: s += 15; why.append("zona: OB + FVG konfluensiya")
    elif plan["kinds"]: s += 8; why.append("zona: " + "+".join(plan["kinds"]))
    if plan["sr_confluence"]: s += 10; why.append("zona H1/H4 S/R bilan mos")
    if plan["liquidity_before_zone"]: s += 7; why.append("zona oldida likvidlik (EQ/sessiya H-L) — sweep ehtimoli")
    if plan["rr"][0] >= 1.5: s += 10; why.append(f"TP1 RR 1:{plan['rr'][0]}")
    if plan["dist_atr1"] > 3: s -= 15; why.append(f"zona narxdan uzoq ({plan['dist_atr1']} ATR H1)")
    if ctx["thin_market"]: s -= 10; why.append("bayram haftasi — likvidlik past")
    if ctx["news_block"]: s -= 30; why.append("yuqori ta'sirli yangilik yaqin")
    if plan["risk_usd_001"] > ctx["max_risk_usd"]: s -= 40; why.append(f"0.01 lot riski {plan['risk_usd_001']}$ > limit {ctx['max_risk_usd']}$")
    return max(0, min(100, s)), why

# ------------------------------------------------------------------------------------------ chart
BG, FG, GRID = "#0f1419", "#d8dee9", "#1f2933"
UPC, DNC = "#26a69a", "#ef5350"

def candles(ax, df, xs, w=0.6):
    for x, (o, h, l, c) in zip(xs, df[["open", "high", "low", "close"]].values):
        col = UPC if c >= o else DNC
        ax.plot([x, x], [l, h], color=col, lw=0.8, zorder=2)
        ax.add_patch(Rectangle((x - w / 2, min(o, c)), w, max(abs(c - o), 1e-6), color=col, zorder=3))

def style(ax):
    ax.set_facecolor(BG); ax.tick_params(colors=FG, labelsize=8)
    for s in ax.spines.values(): s.set_color(GRID)
    ax.grid(color=GRID, lw=0.6); ax.yaxis.tick_right()

def xticks(ax, idx, step):
    pos = list(range(0, len(idx), step))
    ax.set_xticks(pos); ax.set_xticklabels([idx[i].strftime("%d %b\n%H:%M") for i in pos], fontsize=7, color=FG)

def mini(ax, df, title, sw, lab, trend, conv):
    style(ax); xs = np.arange(len(df)); candles(ax, df, xs, 0.55)
    ax.plot(xs, ema(df["close"], 50).values, color="#f6c177", lw=1, label="EMA50")
    ax.plot(xs, ema(df["close"], 200).values, color="#9ccfd8", lw=1, label="EMA200")
    pos = {t: i for i, t in enumerate(df.index)}
    pts = [(pos[s[1]], s[3]) for s in sw if s[1] in pos]
    if pts: ax.plot([p[0] for p in pts], [p[1] for p in pts], color="#c4a7e7", lw=0.9, alpha=0.8)
    for s, lb in zip(sw, lab):
        if s[1] in pos:
            ax.annotate(lb, (pos[s[1]], s[3]), xytext=(0, 7 if s[2] == "H" else -12), textcoords="offset points",
                        ha="center", fontsize=7, color="#c4a7e7", weight="bold")
    col = {"BULLISH": UPC, "BEARISH": DNC}.get(trend, "#e0af68")
    ax.set_title(f"{title}  —  trend: {trend}", color=col, fontsize=10, loc="left", weight="bold")
    xticks(ax, df.index, max(1, len(df) // 5)); ax.legend(loc="upper left", fontsize=7, facecolor=BG, labelcolor=FG, framealpha=0.6)

def draw(ctx, plan_side, plans, bias, scores, out_png, src_note):
    m = ctx["m15"].iloc[-160:]
    fig = plt.figure(figsize=(19, 11), facecolor=BG)
    gs = fig.add_gridspec(3, 4, height_ratios=[1, 1, 0.62], hspace=0.38, wspace=0.28)
    ax = fig.add_subplot(gs[0:2, 0:3]); style(ax)
    xs = np.arange(len(m)); pos = {t: i for i, t in enumerate(m.index)}; X1 = len(m) + 14
    # sessions (UTC): Asia 00-07, London 07-16, New York 13-21 (shaded only London/NY)
    for i, t in enumerate(m.index):
        h = t.hour
        if 7 <= h < 13: ax.axvspan(i - 0.5, i + 0.5, color="#1d3557", alpha=0.25, lw=0)
        elif 13 <= h < 16: ax.axvspan(i - 0.5, i + 0.5, color="#3a2d5c", alpha=0.35, lw=0)
        elif 16 <= h < 21: ax.axvspan(i - 0.5, i + 0.5, color="#3d2b1f", alpha=0.25, lw=0)
    candles(ax, m, xs)
    p = ctx["price"]; lo_v, hi_v = m["low"].min(), m["high"].max()
    # S/R
    for lv in ctx["sr"]:
        if lo_v - 3 * ctx["atr1"] < lv["price"] < hi_v + 3 * ctx["atr1"]:
            c = "#e0af68"
            ax.axhline(lv["price"], color=c, lw=0.9 + 0.3 * min(lv["touches"], 4), ls="-", alpha=0.75, zorder=1)
            ax.text(1, lv["price"], f" S/R {lv['price']:.2f} ({lv['touches']}x)", color=c, fontsize=7.5, va="bottom")
    # FVG
    for g in ctx["fvg"]:
        if g["t"] in pos and g["filled"] < 0.9:
            c = "#4fc3f7" if g["dir"] == "bull" else "#f48fb1"
            ax.add_patch(Rectangle((pos[g["t"]] - 0.5, g["bot"]), X1 - pos[g["t"]], g["top"] - g["bot"], color=c, alpha=0.16, lw=0, zorder=1))
            ax.text(pos[g["t"]] + 0.5, g["top"], "FVG", color=c, fontsize=7, va="bottom")
    # Order blocks
    for ob in ctx["obs"]:
        if ob["t"] in pos:
            c = UPC if ob["dir"] == "bull" else DNC
            ax.add_patch(Rectangle((pos[ob["t"]] - 0.5, ob["bot"]), X1 - pos[ob["t"]], ob["top"] - ob["bot"],
                                   facecolor=c, alpha=0.18, edgecolor=c, lw=1, zorder=1))
            ax.text(pos[ob["t"]] + 0.5, ob["bot"] if ob["dir"] == "bull" else ob["top"],
                    ("Bullish OB" if ob["dir"] == "bull" else "Bearish OB") + f" ({ob['src']})",
                    color=c, fontsize=7, va="top" if ob["dir"] == "bull" else "bottom", weight="bold")
    # liquidity: equal highs/lows, previous day H/L, Asian range
    for e in ctx["eq"]:
        if e["t2"] in pos:
            c = "#ffd54f"
            x0 = pos.get(e["t1"], 0)
            ax.plot([x0, pos[e["t2"]] + 6], [e["price"]] * 2, color=c, ls=":", lw=1.4)
            ax.text(pos[e["t2"]] + 6, e["price"], " $$$ EQH" if e["kind"] == "H" else " $$$ EQL", color=c, fontsize=7.5, va="center", weight="bold")
    for name, val in ctx["liq_lines"].items():
        if val and lo_v - 2 * ctx["atr1"] < val < hi_v + 2 * ctx["atr1"]:
            ax.axhline(val, color="#90a4ae", ls="--", lw=0.9, alpha=0.8)
            ax.text(len(m) - 1, val, f"{name} {val:.2f} ", color="#b0bec5", fontsize=7, ha="right", va="bottom")
    # structure on M15
    sw = [s for s in ctx["m15_sw"] if s[1] in pos]
    lab = ctx["m15_lab"][-len(sw):] if sw else []
    for s, lb in zip(sw, lab):
        ax.annotate(lb, (pos[s[1]], s[3]), xytext=(0, 8 if s[2] == "H" else -13), textcoords="offset points",
                    ha="center", fontsize=7.5, color="#c4a7e7", weight="bold")
    for ev in ctx["m15_events"]:
        if ev[1] in pos and ev[5] in pos:
            c = UPC if ev[3] == "up" else DNC
            ax.plot([pos[ev[5]], pos[ev[1]]], [ev[4]] * 2, color=c, lw=1.1, ls="-.")
            ax.text((pos[ev[5]] + pos[ev[1]]) / 2, ev[4], ev[2], color=c, fontsize=7.5, ha="center",
                    va="bottom" if ev[3] == "up" else "top", weight="bold")
    # trendline through last two H1-confirmed swing lows (up) / highs (down)
    tl = ctx.get("trendline")
    if tl:
        (t1, y1), (t2, y2) = tl
        if t1 in pos and t2 in pos:
            x1, x2 = pos[t1], pos[t2]; slope = (y2 - y1) / (x2 - x1)
            ax.plot([x1, X1], [y1, y1 + slope * (X1 - x1)], color="#80cbc4", lw=1.6)
            ax.text(x2, y2, " trendline", color="#80cbc4", fontsize=7.5, va="top")
    # trade plan
    for side in ("BUY", "SELL"):
        pl = plans.get(side)
        if not pl: continue
        main = side == plan_side
        c = UPC if side == "BUY" else DNC
        a = 0.30 if main else 0.12
        x0 = len(m) - 2
        ax.add_patch(Rectangle((x0, pl["zone_bot"]), X1 - x0, pl["zone_top"] - pl["zone_bot"], facecolor=c, alpha=a, edgecolor=c, lw=1.5 if main else 0.8, zorder=4))
        lbl = f"{side} ZONA" if main else f"{side} zona (trendga qarshi)"
        ax.text(x0 - 24, pl["zone_top"] if side == "SELL" else pl["zone_bot"], f"{lbl} {pl['zone_bot']:.2f}–{pl['zone_top']:.2f}",
                color="white", fontsize=8 if main else 7, ha="left", va="top" if side == "SELL" else "bottom", weight="bold", zorder=6,
                bbox=dict(boxstyle="round,pad=0.2", fc=c, ec="none", alpha=0.75 if main else 0.35))
        if main:
            ax.hlines(pl["entry"], x0, X1, color="white", lw=1.6, zorder=5)
            ax.text(X1 + 0.3, pl["entry"], f"ENTRY {pl['entry']:.2f}", color="white", fontsize=8.5, va="center", weight="bold")
            ax.hlines(pl["sl"], x0, X1, color="#ff1744", lw=1.8, zorder=5)
            ax.text(X1 + 0.3, pl["sl"], f"SL / INVALID {pl['sl']:.2f}", color="#ff5252", fontsize=8.5, va="center", weight="bold")
            for k, (tp, rr) in enumerate(zip(pl["tp"], pl["rr"]), 1):
                ax.hlines(tp, x0, X1, color="#00e676", lw=1.4, ls="--", zorder=5)
                ax.text(X1 + 0.3, tp, f"TP{k} {tp:.2f}  (1:{rr:.1f})", color="#69f0ae", fontsize=8.5, va="center", weight="bold")
    ax.axhline(p, color="#ffffff", lw=0.7, ls=":")
    ax.text(len(m) - 1, p, f" {p:.2f} ", color=BG, fontsize=8.5, weight="bold", va="center", ha="left",
            bbox=dict(boxstyle="round,pad=0.2", fc="#ffffff", ec="none"), zorder=7)
    ys = [lo_v, hi_v, p]
    if plan_side and plans.get(plan_side):
        ys += [plans[plan_side]["sl"]] + plans[plan_side]["tp"]
    pad = (max(ys) - min(ys)) * 0.05
    ax.set_ylim(min(ys) - pad, max(ys) + pad); ax.set_xlim(-1, X1 + 26)
    for t in ax.texts:
        if t.get_position()[0] < X1: t.set_clip_on(True)
    xticks(ax, m.index, 16)
    ttl = (f"XAUUSD  M15   |   {ctx['stamp']} UTC  ({ctx['stamp_tk']} Toshkent)   |   narx {p:.2f}   |   "
           f"H4 {ctx['h4']['trend']} · H1 {ctx['h1']['trend']}   |   ATR M15 {ctx['atr15']:.2f} · H1 {ctx['atr1']:.2f}")
    ax.set_title(ttl, color=FG, fontsize=11.5, loc="left", weight="bold")
    ax.text(0.003, 0.004, src_note, transform=ax.transAxes, color="#8a94a6", fontsize=7.5, va="bottom")
    ax.text(0.003, 0.985, "Sessiyalar: ■ London  ■ London+NY  ■ New York (UTC)", transform=ax.transAxes, color="#8a94a6", fontsize=7.5, va="top")

    mini(fig.add_subplot(gs[0, 3]), ctx["h4df"].iloc[-90:], "H4", ctx["h4_sw"], ctx["h4_lab"], ctx["h4"]["trend"], None)
    mini(fig.add_subplot(gs[1, 3]), ctx["h1df"].iloc[-120:], "H1", ctx["h1_sw"], ctx["h1_lab"], ctx["h1"]["trend"], None)

    # report panel
    axr = fig.add_subplot(gs[2, :]); axr.axis("off"); axr.set_facecolor(BG)
    pl = plans.get(plan_side) if plan_side else None
    verdict_col = UPC if plan_side == "BUY" else DNC if plan_side == "SELL" else "#e0af68"
    head = ctx["verdict"]
    axr.text(0.0, 0.95, head, color=verdict_col, fontsize=15, weight="bold", va="top", transform=axr.transAxes)
    lines = []
    if pl:
        lines += [f"Kirish zonasi: {pl['zone_bot']:.2f} – {pl['zone_top']:.2f}  ({'+'.join(pl['kinds'])})      Entry (limit): {pl['entry']:.2f}      "
                  f"SL: {pl['sl']:.2f}  (risk {pl['risk_usd_001']:.2f}$ / 0.01 lot)",
                  f"TP1 {pl['tp'][0]:.2f} (1:{pl['rr'][0]})     TP2 {pl['tp'][1]:.2f} (1:{pl['rr'][1]})     TP3 {pl['tp'][2]:.2f} (1:{pl['rr'][2]})"
                  f"      Signal kuchi: {scores[plan_side][0]}/100"]
    lines += ["Sabablar: " + "; ".join(scores[plan_side][1]) if plan_side else "Sabab: " + ctx["no_trade_reason"],
              "Bekor bo'ladi: " + ctx["invalid_text"],
              "Kirmang: " + ctx["avoid_text"]]
    for k, ln in enumerate(lines):
        axr.text(0.0, 0.66 - k * 0.17, ln, color=FG, fontsize=9.6, va="top", transform=axr.transAxes, wrap=True)
    fig.savefig(out_png, dpi=110, facecolor=BG, bbox_inches="tight")
    plt.close(fig)

# ------------------------------------------------------------------------------- MT5 plan export
def write_mt5_plan(path, ctx, plans, pick, basis, server_utc):
    """Rows for TAI_DrawPlan.mq5 (times in server time, MT5 colors as BGR ints)."""
    def tt(t): return (t + pd.Timedelta(hours=server_utc)).strftime("%Y.%m.%d %H:%M")
    def bgr(hexc): r, g, b = int(hexc[1:3], 16), int(hexc[3:5], 16), int(hexc[5:7], 16); return b * 65536 + g * 256 + r
    m = ctx["m15"]; t_end = m.index[-1] + pd.Timedelta(hours=8)
    rows = []
    for k, lv in enumerate(ctx["sr"]):
        rows.append(("HLINE", f"SR{k}", tt(m.index[-1]), lv["price"], tt(m.index[-1]), 0, bgr("#e0af68"), f"S/R {lv['price']:.2f} ({lv['touches']}x)"))
    for k, g in enumerate(g for g in ctx["fvg"] if g["filled"] < 0.9):
        rows.append(("RECT", f"FVG{k}", tt(g["t"]), g["top"], tt(t_end), g["bot"], bgr("#4fc3f7" if g["dir"] == "bull" else "#f48fb1"), "FVG"))
    for k, o in enumerate(ctx["obs"]):
        rows.append(("RECT", f"OB{k}", tt(o["t"]), o["top"], tt(t_end), o["bot"], bgr("#26a69a" if o["dir"] == "bull" else "#ef5350"), f"{o['dir']} OB"))
    for k, e in enumerate(ctx["eq"]):
        rows.append(("TREND", f"LIQ{k}", tt(e["t1"]), e["price"], tt(e["t2"]), e["price"], bgr("#ffd54f"), "$$$ EQ" + e["kind"]))
    if ctx.get("trendline"):
        (t1, y1), (t2, y2) = ctx["trendline"]
        rows.append(("TREND", "TL", tt(t1), y1, tt(t2), y2, bgr("#80cbc4"), "trendline"))
    if pick and plans.get(pick):
        pl = plans[pick]
        rows.append(("RECT", "ZONE", tt(m.index[-1]), pl["zone_top"], tt(t_end), pl["zone_bot"], bgr("#26a69a" if pick == "BUY" else "#ef5350"), f"{pick} ZONA"))
        rows.append(("HLINE", "ENTRY", "", pl["entry"], "", 0, bgr("#ffffff"), f"ENTRY {pl['entry']:.2f}"))
        rows.append(("HLINE", "SL", "", pl["sl"], "", 0, bgr("#ff1744"), f"SL {pl['sl']:.2f}"))
        for k, (tp, rr) in enumerate(zip(pl["tp"], pl["rr"]), 1):
            rows.append(("HLINE", f"TP{k}", "", tp, "", 0, bgr("#00e676"), f"TP{k} {tp:.2f} 1:{rr:.1f}"))
    with open(path, "w") as f:
        for r in rows:
            vals = list(r)
            for i in (3, 5):
                if isinstance(vals[i], float): vals[i] = f"{vals[i]:.2f}"
            f.write(";".join(str(v) for v in vals) + "\n")

# ------------------------------------------------------------------------------------------- main
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--yahoo-dir"); ap.add_argument("--mt5-dir")
    ap.add_argument("--basis", type=float, default=0.0, help="subtract from proxy prices to get XAUUSD")
    ap.add_argument("--server-utc", type=float, default=2.0)
    ap.add_argument("--spread", type=float, default=0.20)
    ap.add_argument("--balance", type=float, default=3000.0)
    ap.add_argument("--risk-pct", type=float, default=0.5)
    ap.add_argument("--news", default="", help="ff_calendar json")
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    if a.mt5_dir:
        m15 = load_mt5(os.path.join(a.mt5_dir, "xau_m15.csv"), a.server_utc)
        h1 = load_mt5(os.path.join(a.mt5_dir, "xau_h1.csv"), a.server_utc)
        src = "Manba: MT5 XAUUSD (MetaQuotes-Demo)"
    else:
        m15 = load_yahoo(os.path.join(a.yahoo_dir, "gc_15m.json")) - a.basis
        h1 = load_yahoo(os.path.join(a.yahoo_dir, "gc_60m.json")) - a.basis
        m15 = m15[m15.index.minute % 15 == 0] if len(m15) > 2 else m15
        src = (f"Manba: COMEX oltin fyuchers GC=F (Yahoo), XAUUSD ga o'girilgan: GC − {a.basis:.1f} "
               f"(MT5 bilan bugungi taqqoslashdan). MT5 narxi bilan solishtirib kiring.")
    last_raw = m15.index[-1]
    h4 = resample(h1, "4h")
    a15, a1, a4 = atr(m15).iloc[-1], atr(h1).iloc[-1], atr(h4).iloc[-1]
    price = float(m15["close"].iloc[-1])
    now = dt.datetime.now(UTC)

    def struct(df, n, mm):
        sw = filter_swings(pivots(df, n), mm)
        lab = label_structure(sw)
        t, info = trend_of(df, sw, lab)
        return sw, lab, t, info
    h4_sw, h4_lab, h4_t, h4_i = struct(h4, 3, 1.0 * a4)
    h1_sw, h1_lab, h1_t, h1_i = struct(h1, 3, 1.0 * a1)
    m15w = m15.iloc[-400:]
    m_sw, m_lab, m_t, m_i = struct(m15w, 3, 1.2 * a15)
    events, st = bos_choch(m15w, m_sw, m_lab)
    fv = fvgs(m15w.iloc[-160:], a15)
    obs = order_blocks(m15w, events, a15)
    obs = [o for o in obs if o["t"] >= m15w.index[-160]][-6:]
    pts = [s[3] for s in h1_sw[-30:]] + [s[3] for s in h4_sw[-15:]]
    sr = sr_levels(pts, 0.5 * a1, price, k=7)
    eq = equal_levels([s for s in m_sw if s[1] >= m15w.index[-160]], 0.25 * a15, "H") + \
         equal_levels([s for s in m_sw if s[1] >= m15w.index[-160]], 0.25 * a15, "L")
    days = m15.groupby(m15.index.date)
    dkeys = sorted(days.groups.keys())
    full = [k for k in dkeys[:-1] if len(days.get_group(k)) >= 40]
    prev = days.get_group(full[-1]) if full else None
    today = m15[m15.index.date == dkeys[-1]]
    asia = today[today.index.hour < 7]
    liq = {"PDH": float(prev["high"].max()) if prev is not None else None,
           "PDL": float(prev["low"].min()) if prev is not None else None,
           "Asia H": float(asia["high"].max()) if len(asia) else None,
           "Asia L": float(asia["low"].min()) if len(asia) else None}
    res_t = [lv["price"] for lv in sr] + [s[3] for s in h1_sw[-12:] if s[2] == "H"] + [v for v in liq.values() if v] + [e["price"] for e in eq if e["kind"] == "H"]
    sup_t = [lv["price"] for lv in sr] + [s[3] for s in h1_sw[-12:] if s[2] == "L"] + [v for v in liq.values() if v] + [e["price"] for e in eq if e["kind"] == "L"]
    # trendline from H1 swings in trend direction
    tl = None
    if h1_t == "BULLISH":
        lows = [s for s in h1_sw if s[2] == "L"][-2:]
        if len(lows) == 2 and lows[1][3] > lows[0][3]: tl = ((lows[0][1], lows[0][3]), (lows[1][1], lows[1][3]))
    elif h1_t == "BEARISH":
        highs = [s for s in h1_sw if s[2] == "H"][-2:]
        if len(highs) == 2 and highs[1][3] < highs[0][3]: tl = ((highs[0][1], highs[0][3]), (highs[1][1], highs[1][3]))
    if tl:  # snap to M15 bar times
        idx = m15w.index
        tl = tuple((idx[idx.get_indexer([t], method="nearest")[0]], y) for t, y in tl)
    # news
    news_block, news_txt = False, []
    if a.news and os.path.exists(a.news):
        for e in json.load(open(a.news)):
            if e.get("impact") == "High" and e.get("country") in ("USD", "ALL"):
                t = pd.Timestamp(e["date"]).tz_convert("UTC")
                news_txt.append(f"{t:%a %d %H:%M} UTC {e['title']}")
                if abs((t - pd.Timestamp(now)).total_seconds()) < 2 * 3600: news_block = True
    thin = now.month == 12 and now.day >= 24 or (now.month == 1 and now.day <= 2)
    ctx = dict(m15=m15w, h1df=h1, h4df=h4, price=price, atr15=a15, atr1=a1, atr4=a4, spread=a.spread,
               h4=dict(trend=h4_t, **h4_i), h1=dict(trend=h1_t, **h1_i), m15_sw=m_sw, m15_lab=m_lab,
               h4_sw=h4_sw, h4_lab=h4_lab, h1_sw=h1_sw, h1_lab=h1_lab,
               m15_events=events, fvg=fv, obs=obs, sr=sr, eq=eq, liq_lines=liq, res_targets=res_t, sup_targets=sup_t,
               trendline=tl, thin_market=thin, news_block=news_block,
               max_risk_usd=a.balance * a.risk_pct / 100.0)
    bias, plans = build_plan(ctx)
    scores = {s: score_plan(s, plans[s], ctx, bias) for s in ("BUY", "SELL")}
    stale_min = (now - last_raw.to_pydatetime()).total_seconds() / 60
    pick = None
    if bias in ("BUY", "SELL") and plans.get(bias) and scores[bias][0] >= 60: pick = bias
    no_reason = []
    if stale_min > 30: no_reason.append(f"ma'lumot {stale_min:.0f} daqiqa eski")
    if bias == "NEUTRAL": no_reason.append(f"H4 ({h4_t}) va H1 ({h1_t}) bir yo'nalishda emas")
    elif not plans.get(bias): no_reason.append("trend tomonida aniq zona yo'q")
    elif scores[bias][0] < 60: no_reason.append(f"{bias} signal kuchi {scores[bias][0]}/100 < 60")
    if stale_min > 30: pick = None
    ctx["no_trade_reason"] = "; ".join(no_reason)
    stamp = last_raw.strftime("%Y-%m-%d %H:%M")
    ctx["stamp"] = stamp; ctx["stamp_tk"] = (last_raw + pd.Timedelta(hours=5)).strftime("%H:%M")
    if pick:
        pl = plans[pick]
        ctx["verdict"] = f"{pick} LIMIT — zona {pl['zone_bot']:.2f}–{pl['zone_top']:.2f}  (narx zonaga kelmaguncha kirmang)"
        ctx["invalid_text"] = (f"M15 sham {pl['sl']:.2f} dan {'past' if pick=='BUY' else 'yuqori'}da yopilsa (struktura buziladi); "
                               f"H1 trend o'zgarsa; 8 soat ichida narx zonaga kelmasa — signal eskiradi")
    else:
        ctx["verdict"] = "NO TRADE — kutish kerak"
        ctx["invalid_text"] = "—"
    av = ["zonada M15 tasdiq shami (rejection/engulfing yoki M5 CHoCH) bo'lmasa", "spread > 0.40 bo'lsa"]
    if news_txt: av.append("yangilikdan ±30 daqiqa: " + ", ".join(news_txt))
    if thin: av.append("bayram haftasi: past likvidlik, keskin sakrashlar")
    ctx["avoid_text"] = "; ".join(av)
    os.makedirs(a.out, exist_ok=True)
    base = os.path.join(a.out, "xau_" + last_raw.strftime("%Y%m%d_%H%M"))
    draw(ctx, pick, plans, bias, scores, base + ".png", src)
    rep = dict(generated_utc=now.isoformat(timespec="seconds"), data_last_bar_utc=stamp, stale_min=round(stale_min, 1),
               source=src, price=round(price, 2), atr_m15=round(a15, 2), atr_h1=round(a1, 2), atr_h4=round(a4, 2),
               h4=dict(trend=h4_t, struct=h4_i["struct"], ema50=round(h4_i["ema50"], 2), ema200=round(h4_i["ema200"], 2)),
               h1=dict(trend=h1_t, struct=h1_i["struct"], ema50=round(h1_i["ema50"], 2), ema200=round(h1_i["ema200"], 2)),
               m15_last_events=[dict(t=str(e[1]), type=e[2], dir=e[3], level=round(e[4], 2)) for e in events[-4:]],
               sr=[dict(price=round(x["price"], 2), touches=x["touches"]) for x in sr],
               fvg=[dict(dir=g["dir"], top=round(g["top"], 2), bot=round(g["bot"], 2), filled=round(g["filled"], 2)) for g in fv if g["filled"] < 0.9],
               ob=[dict(dir=o["dir"], top=round(o["top"], 2), bot=round(o["bot"], 2), src=o["src"]) for o in obs],
               liquidity=dict(**{k: (round(v, 2) if v else None) for k, v in liq.items()},
                              eq=[dict(kind=e["kind"], price=round(e["price"], 2)) for e in eq]),
               bias=bias, verdict=ctx["verdict"], pick=pick, plans=plans,
               scores={k: dict(score=v[0], why=v[1]) for k, v in scores.items()},
               no_trade_reason=ctx["no_trade_reason"], invalid=ctx["invalid_text"], avoid=ctx["avoid_text"], news=news_txt)
    json.dump(rep, open(base + ".json", "w"), indent=1, default=str, ensure_ascii=False)
    write_mt5_plan(base + "_mt5plan.csv", ctx, plans, pick, a.basis if not a.mt5_dir else 0.0, a.server_utc)
    print(json.dumps(rep, indent=1, default=str, ensure_ascii=False))
    print("PNG", base + ".png")

if __name__ == "__main__":
    main()
