import bisect
import datetime as dt
import math
import statistics as st

import MetaTrader5 as mt5

START_CAPITAL = 139.11

mt5.initialize()
SYM = "GOLD-T"
r15 = mt5.copy_rates_range(SYM, mt5.TIMEFRAME_M15, dt.datetime(2025, 6, 1), dt.datetime(2026, 12, 11))
r4 = mt5.copy_rates_range(SYM, mt5.TIMEFRAME_H4, dt.datetime(2025, 6, 1), dt.datetime(2026, 12, 11))
info = mt5.symbol_info(SYM)
spread_usd = info.spread * info.point
min_dist = info.trade_stops_level * info.point
mt5.shutdown()

t15 = [int(x["time"]) for x in r15]
o15 = [x["open"] for x in r15]
h15 = [x["high"] for x in r15]
l15 = [x["low"] for x in r15]
c15 = [x["close"] for x in r15]
t4 = [int(x["time"]) for x in r4]
c4 = [x["close"] for x in r4]
BAL = START_CAPITAL


def ema_series(vals, period):
    a = 2.0 / (period + 1.0)
    out = [None] * len(vals)
    out[period - 1] = sum(vals[:period]) / period
    for i in range(period, len(vals)):
        out[i] = vals[i] * a + out[i - 1] * (1.0 - a)
    return out


ema4 = ema_series(c4, 50)


def bias_at(ts):
    k = bisect.bisect_right(t4, ts) - 1
    if k < 49 or ema4[k] is None:
        return 0
    return 1 if c4[k] > ema4[k] else (-1 if c4[k] < ema4[k] else 0)


def atr_at(i, period=14):
    if i < period:
        return 0.0
    trs = []
    for k in range(i - period + 1, i + 1):
        pc = c15[k - 1]
        trs.append(max(h15[k] - l15[k], abs(h15[k] - pc), abs(l15[k] - pc)))
    return sum(trs) / period


def run(sl_mult, tp_mult, breakout=20):
    pnl = []
    i = breakout
    while i < len(t15) - 1:
        bias = bias_at(t15[i])
        if bias != 0:
            hi = max(h15[i - breakout:i])
            lo = min(l15[i - breakout:i])
            close = c15[i]
            if (bias > 0 and close > hi) or (bias < 0 and close < lo):
                atr = atr_at(i)
                if atr > 0:
                    dist = max(sl_mult * atr, min_dist)
                    entry = o15[i + 1]
                    sl = entry - dist if bias > 0 else entry + dist
                    tp = entry + tp_mult * atr if bias > 0 else entry - tp_mult * atr
                    ex = None
                    exi = None
                    for j in range(i + 1, len(t15)):
                        if bias > 0:
                            if l15[j] <= sl:
                                ex, exi = sl, j
                                break
                            if h15[j] >= tp:
                                ex, exi = tp, j
                                break
                        else:
                            if h15[j] >= sl:
                                ex, exi = sl, j
                                break
                            if l15[j] <= tp:
                                ex, exi = tp, j
                                break
                    if ex is not None:
                        gross = (ex - entry) if bias > 0 else (entry - ex)
                        pnl.append(gross - spread_usd)
                        i = exi + 1
                        continue
        i += 1
    if len(pnl) < 10:
        return None
    wins = [x for x in pnl if x > 0]
    gp = sum(wins)
    gl = abs(sum(x for x in pnl if x <= 0))
    pf = gp / gl if gl > 0 else math.inf
    se = st.stdev(pnl) / math.sqrt(len(pnl))
    tstat = st.mean(pnl) / se
    eq = BAL
    peak = BAL
    dd = 0.0
    ruin = None
    streak = 0
    maxstreak = 0
    for k, v in enumerate(pnl):
        eq += v
        peak = max(peak, eq)
        dd = max(dd, peak - eq)
        if eq <= 0 and ruin is None:
            ruin = k + 1
        if v <= 0:
            streak += 1
            maxstreak = max(maxstreak, streak)
        else:
            streak = 0
    return {
        "n": len(pnl),
        "wr": len(wins) / len(pnl) * 100,
        "pf": pf,
        "mean": st.mean(pnl),
        "t": tstat,
        "dd": dd,
        "ruin": ruin,
        "streak": maxstreak,
        "dist": dist,
    }


print(f"spread={spread_usd:.2f} USD | min_dist={min_dist:.2f} USD | capital={BAL:.2f} USD")
print("SLxATR TPxATR |    n   win%     PF   moyUSD     t   DDmaxUSD  DD%solde  stop   maxStreak  SLdistUSD")
for sl in (0.1, 0.25, 0.5, 0.75, 1.0):
    for tp in (1.0, 2.0, 3.0):
        r = run(sl, tp)
        if not r:
            continue
        ruin = str(r["ruin"]) if r["ruin"] else "-"
        print(f"{sl:6.2f} {tp:6.2f} | {r['n']:5d} {r['wr']:6.1f} {r['pf']:7.3f} {r['mean']:+8.2f} "
              f"{r['t']:+5.2f} {r['dd']:9.2f} {r['dd']/BAL*100:8.1f} {ruin:>6} {r['streak']:9d} {r['dist']:9.2f}")
