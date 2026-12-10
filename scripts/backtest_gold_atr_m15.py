import bisect
import datetime as dt
import statistics as st

import MetaTrader5 as mt5

START_CAPITAL = 139.11

mt5.initialize()
SYM = "GOLD-T"
START = dt.datetime(2025, 6, 1)
END = dt.datetime(2026, 12, 11)

r15 = mt5.copy_rates_range(SYM, mt5.TIMEFRAME_M15, START, END)
r4 = mt5.copy_rates_range(SYM, mt5.TIMEFRAME_H4, START, END)
if r15 is None or r4 is None or len(r15) < 200 or len(r4) < 60:
    print(f"DONNEES INSUFFISANTES m15={0 if r15 is None else len(r15)} h4={0 if r4 is None else len(r4)}")
    mt5.shutdown()
    raise SystemExit(1)

t15 = [int(x["time"]) for x in r15]
o15 = [x["open"] for x in r15]
h15 = [x["high"] for x in r15]
l15 = [x["low"] for x in r15]
c15 = [x["close"] for x in r15]
t4 = [int(x["time"]) for x in r4]
c4 = [x["close"] for x in r4]

info = mt5.symbol_info(SYM)
spread_usd = info.spread * info.point
contract = info.trade_contract_size
lot = 0.01
usd_per_price = lot * contract
mt5.shutdown()

print(f"barres M15={len(t15)} ({dt.datetime.fromtimestamp(t15[0])} -> {dt.datetime.fromtimestamp(t15[-1])})")
print(f"barres H4={len(t4)} | spread={spread_usd:.2f} USD | contrat={contract} oz | 1 USD de prix = {usd_per_price:.2f} USD P&L")


def ema_series(vals, period):
    a = 2.0 / (period + 1.0)
    out = [None] * len(vals)
    if len(vals) < period:
        return out
    out[period - 1] = sum(vals[:period]) / period
    for i in range(period, len(vals)):
        out[i] = vals[i] * a + out[i - 1] * (1.0 - a)
    return out


ema4 = ema_series(c4, 50)


def bias_at(ts):
    k = bisect.bisect_right(t4, ts) - 1
    if k < 49 or ema4[k] is None:
        return 0
    if c4[k] > ema4[k]:
        return 1
    if c4[k] < ema4[k]:
        return -1
    return 0


def atr_at(i, period=14):
    if i < period:
        return 0.0
    trs = []
    for k in range(i - period + 1, i + 1):
        pc = c15[k - 1]
        trs.append(max(h15[k] - l15[k], abs(h15[k] - pc), abs(l15[k] - pc)))
    return sum(trs) / period


BREAKOUT = 20
SL_MULT = 1.0
TP_MULT = 2.0
trades = []
i = BREAKOUT
while i < len(t15) - 1:
    bias = bias_at(t15[i])
    if bias != 0:
        hi = max(h15[i - BREAKOUT:i])
        lo = min(l15[i - BREAKOUT:i])
        close = c15[i]
        if (bias > 0 and close > hi) or (bias < 0 and close < lo):
            atr = atr_at(i)
            if atr > 0:
                entry = o15[i + 1]
                if bias > 0:
                    sl = entry - SL_MULT * atr
                    tp = entry + TP_MULT * atr
                else:
                    sl = entry + SL_MULT * atr
                    tp = entry - TP_MULT * atr
                exit_price = None
                exit_i = None
                reason = None
                for j in range(i + 1, len(t15)):
                    if bias > 0:
                        if l15[j] <= sl:
                            exit_price, exit_i, reason = sl, j, "SL"
                            break
                        if h15[j] >= tp:
                            exit_price, exit_i, reason = tp, j, "TP"
                            break
                    else:
                        if h15[j] >= sl:
                            exit_price, exit_i, reason = sl, j, "SL"
                            break
                        if l15[j] <= tp:
                            exit_price, exit_i, reason = tp, j, "TP"
                            break
                if exit_price is not None:
                    gross = (exit_price - entry) if bias > 0 else (entry - exit_price)
                    net = gross * usd_per_price - spread_usd
                    trades.append({
                        "entry_time": dt.datetime.fromtimestamp(t15[i + 1]),
                        "exit_time": dt.datetime.fromtimestamp(t15[exit_i]),
                        "side": "BUY" if bias > 0 else "SELL",
                        "entry": entry,
                        "exit": exit_price,
                        "net": net,
                        "reason": reason,
                        "bars": exit_i - i,
                    })
                    i = exit_i + 1
                    continue
    i += 1


def report(label, subset, balance=START_CAPITAL):
    if not subset:
        print(f"{label}: aucun trade")
        return
    pnl = [x["net"] for x in subset]
    wins = [x for x in pnl if x > 0]
    losses = [x for x in pnl if x <= 0]
    gp = sum(wins)
    gl = abs(sum(losses))
    pf = gp / gl if gl > 0 else float("inf")
    eq = balance
    peak = balance
    maxdd = 0.0
    for v in pnl:
        eq += v
        peak = max(peak, eq)
        maxdd = max(maxdd, peak - eq)
    tps = sum(1 for x in subset if x["reason"] == "TP")
    se = st.stdev(pnl) / (len(pnl) ** 0.5)
    tstat = st.mean(pnl) / se
    streak = 0
    maxstreak = 0
    for v in pnl:
        if v <= 0:
            streak += 1
            maxstreak = max(maxstreak, streak)
        else:
            streak = 0
    eq = balance
    ruin = None
    for k, v in enumerate(pnl):
        eq += v
        if eq <= 0:
            ruin = (k + 1, subset[k]["exit_time"])
            break
    print(f"t-stat={tstat:.2f} IC95=[{st.mean(pnl)-1.96*se:+.2f}, {st.mean(pnl)+1.96*se:+.2f}] USD | serie max de pertes={maxstreak}")
    if ruin:
        print(f"RUINE: solde <= 0 apres {ruin[0]} trades, le {ruin[1]}")
    else:
        print("RUINE: aucun point de solde <= 0 dans cet echantillon")
    print(f"{label}: n={len(pnl)} gagnants={len(wins)} ({len(wins)/len(pnl)*100:.1f}%) TP={tps} SL={len(pnl)-tps}")
    print(f"  P&L net total={sum(pnl):+.2f} USD | moyenne={st.mean(pnl):+.2f} USD | ecart-type={st.stdev(pnl):.2f} USD")
    print(f"  gross profit={gp:+.2f} | gross loss={gl:.2f} | profit factor={pf:.3f}")
    print(f"  max drawdown={maxdd:.2f} USD ({maxdd/balance*100:.1f}% du solde de depart {balance:.2f})")
    print(f"  duree moyenne={st.mean([x['bars'] for x in subset]):.1f} barres M15")


report("TOUT", trades)
mid = t15[0] + int((t15[-1] - t15[0]) * 0.7)
report("IN-SAMPLE (70% temps, avant " + dt.datetime.fromtimestamp(mid).strftime("%Y-%m-%d") + ")",
       [x for x in trades if int(x["entry_time"].timestamp()) < mid], START_CAPITAL)
report("HORS-ECHANTILLON (30% temps)", [x for x in trades if int(x["entry_time"].timestamp()) >= mid], START_CAPITAL)
