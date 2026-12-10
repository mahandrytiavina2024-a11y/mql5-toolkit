import datetime as dt
import json
import statistics as st
from collections import defaultdict

import MetaTrader5 as mt5

START_CAPITAL = 139.11

mt5.initialize()
START = dt.datetime(2026, 12, 10)
END = dt.datetime(2026, 12, 11)

deals = mt5.history_deals_get(START, END)
rows = []
for d in deals:
    if d.magic in (76543, 76544):
        rows.append({
            "time": dt.datetime.fromtimestamp(d.time),
            "ticket": d.ticket,
            "order": d.order,
            "magic": d.magic,
            "entry": d.entry,
            "type": d.type,
            "volume": d.volume,
            "price": d.price,
            "profit": d.profit,
            "comment": d.comment,
        })
rows.sort(key=lambda r: r["time"])
entries = [r for r in rows if r["entry"] == 0]
exits = [r for r in rows if r["entry"] == 1]
print(f"deals={len(rows)} entries={len(entries)} exits={len(exits)}")

for magic in (76543, 76544):
    seq = [r for r in entries if r["magic"] == magic]
    print(f"\n--- magic {magic} : {len(seq)} entrees ---")
    prev = None
    for r in seq:
        gap = ""
        if prev:
            gap = f"dP={r['price'] - prev['price']:+.2f} dt={(r['time'] - prev['time']).total_seconds():.0f}s"
        side = "SELL" if r["type"] == 1 else "BUY "
        print(f"{r['time'].strftime('%H:%M:%S')} {side} {r['volume']:.2f} @ {r['price']:.2f} {r['comment']:<6} {gap}")
        prev = r

rates = mt5.copy_rates_range("GOLD-T", mt5.TIMEFRAME_M1, START, END)
bars = [
    {
        "time": dt.datetime.fromtimestamp(b["time"]),
        "open": b["open"],
        "high": b["high"],
        "low": b["low"],
        "close": b["close"],
        "tick": b["tick_volume"],
    }
    for b in rates
]
print(f"\nbarres M1 chargees: {len(bars)} de {bars[0]['time']} a {bars[-1]['time']}")


def atr_at(idx, period=14):
    trs = []
    for i in range(max(1, idx - period + 1), idx + 1):
        prev_close = bars[i - 1]["close"]
        trs.append(max(
            bars[i]["high"] - bars[i]["low"],
            abs(bars[i]["high"] - prev_close),
            abs(bars[i]["low"] - prev_close),
        ))
    return st.mean(trs) if trs else None


def features(r):
    idx = None
    for i, b in enumerate(bars):
        if b["time"] <= r["time"] < b["time"] + dt.timedelta(seconds=60):
            idx = i
            break
    if idx is None or idx < 20:
        return None
    bar = bars[idx]
    window = bars[idx - 20:idx]
    hi = max(b["high"] for b in window)
    lo = min(b["low"] for b in window)
    a = atr_at(idx)
    pos = (r["price"] - lo) / (hi - lo) if hi != lo else None
    return {
        "time": r["time"].strftime("%H:%M:%S"),
        "side": "S" if r["type"] == 1 else "B",
        "vol": r["volume"],
        "price": r["price"],
        "tag": r["comment"],
        "magic": r["magic"],
        "atr14": round(a, 2),
        "pos20": round(pos, 2) if pos is not None else None,
        "d_hi": round(r["price"] - hi, 2),
        "d_lo": round(r["price"] - lo, 2),
        "bar_dir": "up" if bar["close"] > bar["open"] else "down",
        "sec": r["time"].second,
    }

feats = [features(r) for r in entries]
feats = [f for f in feats if f]
print(f"\nentrees alignees sur M1: {len(feats)}/{len(entries)}")
print("time  sd vol  price   tag    magic  ATR14 pos20  dHi    dLo   bar   sec")
for f in feats:
    print(f"{f['time']} {f['side']}  {f['vol']:.2f} {f['price']:8.2f} {f['tag']:<6} {f['magic']} "
          f"{f['atr14']:6.2f} {str(f['pos20']):>5} {f['d_hi']:+7.2f} {f['d_lo']:+7.2f} {f['bar_dir']:<4} {f['sec']:>2}")

with open(r"bot_entries.json", "w", encoding="utf-8") as fh:
    json.dump({"rows": rows, "features": feats}, fh, indent=2, default=str)

by_side = defaultdict(list)
for f in feats:
    by_side[(f["magic"], f["tag"])].append(f)
print("\n--- stats par (magic, tag) ---")
for key, vals in sorted(by_side.items()):
    p = [v["pos20"] for v in vals if v["pos20"] is not None]
    a = [v["atr14"] for v in vals]
    print(f"{key}: n={len(vals)} ATR14 moyen={st.mean(a):.2f} pos20 moyen={st.mean(p):.2f} "
          f"min={min(p):.2f} max={max(p):.2f}")

mt5.shutdown()
