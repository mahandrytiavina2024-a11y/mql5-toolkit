#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
quant_check.py - mandatory quantitative gate for the /trade ritual.

Turns a trade plan into numbers a desk would accept:
  - risk in USD and % of balance (read from the live account, not typed by hand)
  - R:R
  - neutral baseline win rate 1/(1+R:R) (a coin flip with this payoff)
  - breakeven win rate (geometric, not arithmetic)
  - geometric growth per trade at the given win rate
  - Monte-Carlo: P(ruin), P(max drawdown > 50%), P(final < start), median final
  - the risk fraction that keeps drawdown risk acceptable + the BALANCE REQUIRED
    to trade this stop distance at that risk with the broker's minimum lot

Sizing model (auto): risk per trade = max(min_lot_risk, balance * risk_frac).
That is the real constraint of a small account: the 0.01-lot floor forces a
fixed USD risk that cannot shrink, so a losing streak is not recoverable by
"risking less". Ruin = balance can no longer fund one more trade at that floor.

Verdict is GO only if a MEASURED win rate beats the baseline AND P(ruin) is
under the threshold AND geometric growth is positive. Unproven = NO-GO.

Usage:
  python quant_check.py --symbol GOLD-T --entry 4140 --sl 4160 --tp 4031
  python quant_check.py --symbol EURUSD-T --entry 1.1208 --sl 1.1250 --tp 1.1113 --winrate 0.42
  python quant_check.py --symbol GOLD-T --entry 4140 --sl 4160 --tp 4031 --balance 500
"""
import argparse
import math
import random
import statistics
import sys

import MetaTrader5 as mt5

DD_FLOOR = 0.50          # a 50% drawdown counts as a failure path
MAX_FANTASY = 1e9        # display cap: fixed-fractional compounding above this is noise


def geometric_growth(f, p, b):
    """Expected log growth per trade."""
    return p * math.log(1 + f * b) + (1 - p) * math.log(1 - f)


def breakeven_winrate(f, b):
    """Win rate where geometric growth = 0."""
    return (-math.log(1 - f)) / (math.log(1 + f * b) - math.log(1 - f))


def monte_carlo(balance, risk_frac, min_risk_usd, p, b, n_trades, n_paths,
                dd_floor=DD_FLOOR, seed=7):
    """Simulate fixed-fractional sizing with a min-lot floor.

    Returns (p_ruin, p_dd, p_below_start, median_final).
      p_ruin  : balance could no longer fund one more trade at the min-lot risk
      p_dd    : path ever dropped below (1 - dd_floor) * starting balance
      p_below : final balance under the starting balance
    """
    rng = random.Random(seed)
    ruin = dd = below = 0
    finals = []
    for _ in range(n_paths):
        bal = balance
        hit_ruin = hit_dd = False
        for _ in range(n_trades):
            r = max(min_risk_usd, bal * risk_frac)
            if r > bal:
                hit_ruin = True
                bal = 0.0
                break
            if rng.random() < p:
                bal += r * b
            else:
                bal -= r
            if bal < balance * (1.0 - dd_floor):
                hit_dd = True
            if bal < min_risk_usd:
                hit_ruin = True
                bal = 0.0
                break
        if hit_ruin:
            ruin += 1
            hit_dd = True
        if hit_dd:
            dd += 1
        if bal < balance:
            below += 1
        finals.append(bal)
    return (ruin / n_paths, dd / n_paths, below / n_paths,
            statistics.median(finals))


def max_viable_risk(balance, p, b, n_trades, threshold, n_paths=4000,
                    dd_floor=DD_FLOOR):
    """Largest risk fraction keeping P(drawdown > dd_floor) under threshold.

    Pure fractional sizing (no min-lot floor), so the answer describes the
    risk the strategy deserves; the caller converts it into a balance
    requirement with the real minimum lot.
    """
    best = None
    for i in range(1, 51):                      # 1% .. 50%
        f = i / 100.0
        _, p_dd, _, _ = monte_carlo(balance, f, 0.0, p, b, n_trades, n_paths,
                                    dd_floor=dd_floor)
        if p_dd <= threshold:
            best = (f, p_dd)
        else:
            break
    return best


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--symbol", required=True)
    ap.add_argument("--entry", type=float, required=True)
    ap.add_argument("--sl", type=float, required=True)
    ap.add_argument("--tp", type=float, required=True)
    ap.add_argument("--lot", type=float, default=0.01)
    ap.add_argument("--winrate", type=float, default=None,
                    help="MEASURED win rate of this exact setup. "
                         "Default = neutral baseline 1/(1+R:R).")
    ap.add_argument("--trades", type=int, default=200)
    ap.add_argument("--paths", type=int, default=20000)
    ap.add_argument("--balance", type=float, default=None,
                    help="override; default reads the live account balance")
    ap.add_argument("--max-ruin", type=float, default=0.05)
    ap.add_argument("--no-mc", action="store_true", help="skip the simulation (fast)")
    args = ap.parse_args()

    if not mt5.initialize():
        print("MT5 initialize FAILED:", mt5.last_error())
        sys.exit(2)
    si = mt5.symbol_info(args.symbol)
    if si is None:
        print("unknown symbol", args.symbol)
        sys.exit(2)
    if not si.visible:
        mt5.symbol_select(args.symbol, True)
        si = mt5.symbol_info(args.symbol)
    acc = mt5.account_info()
    balance = args.balance if args.balance is not None else acc.balance
    tick = mt5.symbol_info_tick(args.symbol)
    mt5.shutdown()

    # trade_tick_value is quoted for 1.00 lot, so scale by the lot actually used.
    usd_per_price_unit = si.trade_tick_value / si.trade_tick_size
    usd_per_tick = si.trade_tick_value * args.lot
    risk_dist = abs(args.sl - args.entry)          # in price units
    reward_dist = abs(args.tp - args.entry)
    risk_pts = risk_dist / si.trade_tick_size      # in broker ticks (points)
    reward_pts = reward_dist / si.trade_tick_size
    risk_usd = risk_dist * usd_per_price_unit * args.lot
    reward_usd = reward_dist * usd_per_price_unit * args.lot
    min_risk_usd = risk_dist * usd_per_price_unit * si.volume_min   # broker floor
    f = risk_usd / balance
    b = reward_usd / risk_usd if risk_usd else 0.0
    p0 = 1.0 / (1.0 + b) if b > 0 else 0.5
    p = args.winrate if args.winrate is not None else p0
    measured = args.winrate is not None

    print("=" * 78)
    print(" QUANT GATE | %s | account %s @ %s" % (args.symbol, acc.login, acc.server))
    print(" balance %.2f | lot %.2f (min %.2f) | tick %.5f = %.2f USD | live bid %s"
          % (balance, args.lot, si.volume_min, si.trade_tick_size, usd_per_tick,
             ("%.5f" % tick.bid) if tick else "n/a"))
    print(" entry %.5f | sl %.5f | tp %.5f" % (args.entry, args.sl, args.tp))
    print("-" * 78)
    print(" risk    %8.2f USD = %5.1f%% of balance   (%.0f points, lot %.2f)"
          % (risk_usd, 100 * f, risk_pts, args.lot))
    print(" reward  %8.2f USD                       (%.0f points)" % (reward_usd, reward_pts))
    print(" R:R     %8.2f" % b)
    print(" min-lot risk floor            : %.2f USD (%.1f%% of balance) -> cannot be reduced"
          % (min_risk_usd, 100 * min_risk_usd / balance))

    if f >= 1.0:
        print("-" * 78)
        print(" VERDICT: NO-GO - the stop alone exceeds the entire balance")
        return

    be = breakeven_winrate(f, b)
    g = geometric_growth(f, p, b)
    print("-" * 78)
    print(" neutral baseline win rate     : %.1f%%  (1/(1+R:R), random entry)"
          % (100 * p0))
    print(" win rate used                 : %.1f%%  (%s)"
          % (100 * p, "MEASURED" if measured else "BASELINE - no measured edge"))
    print(" edge over baseline            : %+.1f points" % (100 * (p - p0)))
    print(" breakeven win rate at this size: %.1f%%" % (100 * be))
    print(" geometric growth per trade    : %+.2f%%" % (100 * g))

    if not args.no_mc:
        p_ruin, p_dd, p_below, med = monte_carlo(
            balance, f, min_risk_usd, p, b, args.trades, args.paths)
        med_txt = ("%.2f" % med) if med < MAX_FANTASY else ">1e9 (compounding fantasy)"
        print(" MC %d trades x %d paths" % (args.trades, args.paths))
        print("   P(ruin, cannot fund next trade) : %.1f%%" % (100 * p_ruin))
        print("   P(max drawdown > %.0f%%)          : %.1f%%" % (100 * DD_FLOOR, 100 * p_dd))
        print("   P(final < start)                : %.0f%%" % (100 * p_below))
        print("   median final balance            : %s USD" % med_txt)

        if p > p0:
            best = max_viable_risk(balance, p, b, args.trades, args.max_ruin)
            if best:
                f_best = best[0]
                need = min_risk_usd / f_best
                print("-" * 78)
                print(" risk keeping P(DD>%.0f%%) <= %.0f%% : %.0f%%  (P=%.1f%%)"
                      % (100 * DD_FLOOR, 100 * args.max_ruin, 100 * f_best, 100 * best[1]))
                print(" BALANCE REQUIRED at that risk   : %.2f USD  (min-lot risk %.2f / %.1f%%)"
                      % (need, min_risk_usd, 100 * f_best))
                if balance < need:
                    print(" -> this account is %.0f%% of the required size: the plan is"
                          % (100 * balance / need))
                    print("    UNDERSIZED, not badly timed. The edge cannot be harvested here.")
            else:
                print(" risk keeping P(DD>%.0f%%) <= %.0f%% : none down to 1%%"
                      % (100 * DD_FLOOR, 100 * args.max_ruin))

        print("-" * 78)
        if not measured:
            print(" VERDICT: NO-GO  (no measured win rate - unproven is not proven)")
        elif p <= p0:
            print(" VERDICT: NO-GO  (win rate %.1f%% <= baseline %.1f%%: no edge)"
                  % (100 * p, 100 * p0))
        elif p_ruin > args.max_ruin:
            print(" VERDICT: NO-GO  (P(ruin) %.1f%% > %.0f%%)"
                  % (100 * p_ruin, 100 * args.max_ruin))
        elif g <= 0:
            print(" VERDICT: NO-GO  (negative geometric growth at the measured win rate)")
        else:
            print(" VERDICT: GO     (edge %+.1f pts, P(ruin) %.1f%%, growth %+.2f%%/trade)"
                  % (100 * (p - p0), 100 * p_ruin, 100 * g))
    else:
        print("-" * 78)
        ok = measured and g > 0 and p > p0
        print(" VERDICT: %s (growth %+.2f%%/trade, breakeven %.1f%%, edge %+.1f pts)"
              % ("GO" if ok else "NO-GO", 100 * g, 100 * be, 100 * (p - p0)))


if __name__ == "__main__":
    main()
