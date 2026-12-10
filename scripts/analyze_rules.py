import json
import statistics as st
from collections import defaultdict

import MetaTrader5 as mt5

START_CAPITAL = 139.11

with open(r"bot_entries.json", encoding="utf-8") as fh:
    data = json.load(fh)
feats = data["features"]

mt5.initialize()
info = mt5.symbol_info("GOLD-T")
print(f"symbole GOLD-T: point={info.point} tick={info.trade_tick_size} contract={info.trade_contract_size} "
      f"spread actuel={info.spread} points")
mt5.shutdown()

by_magic = defaultdict(list)
for f in feats:
    by_magic[f["magic"]].append(f)

print("\n--- pas de grille : paires MSEA|n -> MSEA|n+1 ---")
steps = defaultdict(list)
for magic, seq in by_magic.items():
    seq = [f for f in seq if f["tag"].startswith("MSEA")]
    for a, b in zip(seq, seq[1:]):
        ta = int(a["tag"].split("|")[1])
        tb = int(b["tag"].split("|")[1])
        if tb != ta + 1:
            continue
        dp = b["price"] - a["price"]
        ratio = dp / a["atr14"] if a["atr14"] else None
        steps[(magic, ta)].append((dp, ratio))
        print(f"magic {magic} | {a['tag']}->{b['tag']} {a['time']}->{b['time']} "
              f"dP={dp:+.2f} USD  dP/ATR={ratio:+.2f}")

print("\n--- statistiques du pas ---")
for key, vals in sorted(steps.items()):
    dp = [v[0] for v in vals]
    rt = [v[1] for v in vals]
    print(f"{key}: n={len(dp)} dP moyen={st.mean(dp):+.3f} USD ecart-type={st.stdev(dp):.3f} "
          f"min={min(dp):+.2f} max={max(dp):+.2f} | dP/ATR moyen={st.mean(rt):+.3f} "
          f"ecart-type={st.stdev(rt):.3f}")

print("\n--- entree initiale (MSEA|1) : localisation dans range 20 barres ---")
for magic in (76543, 76544):
    v = [f["pos20"] for f in by_magic[magic] if f["tag"] == "MSEA|1" and f["pos20"] is not None]
    print(f"magic {magic}: n={len(v)} pos20 moyen={st.mean(v):+.3f} median={st.median(v):+.3f} "
          f"ecart-type={st.stdev(v):.3f} min={min(v):+.2f} max={max(v):+.2f}")

print("\n--- DRAGON : ouverture simultanee des deux sens ---")
for f in feats:
    if f["tag"].startswith("DRAGON"):
        print(f"{f['time']} magic={f['magic']} {f['side']} {f['vol']:.2f} @{f['price']:.2f} {f['tag']}")

print("\n---Sorties : profit par magic---")
for magic in (76543, 76544):
    outs = [r for r in data["rows"] if r["magic"] == magic and r["entry"] == 1]
    p = [r["profit"] for r in outs]
    print(f"magic {magic}: n={len(p)} somme={sum(p):+.2f} USD moyen={st.mean(p):+.2f} "
          f"ecart-type={st.stdev(p):.2f} min={min(p):+.2f} max={max(p):+.2f}")
