#property version   "1.00"
#property description "Gold M15 ATR breakout, no grid"

#include <Trade/Trade.mqh>

input uint    InpMagic        = 76545;
input double  InpLot          = 0.01;
input int     InpATRPeriod    = 14;
input double  InpSL_ATR       = 1.0;
input double  InpTP_ATR       = 2.0;
input int     InpBreakoutBars = 20;
input int     InpEMAPeriodH4  = 50;
input int     InpMaxSpread    = 150;
input int     InpSlippage     = 50;
input bool    InpUseSession   = false;
input int     InpSessionStart = 14;
input int     InpSessionEnd   = 17;

CTrade trade;
int atrHandle = INVALID_HANDLE;
int emaHandle = INVALID_HANDLE;
datetime lastBar = 0;

int OnInit()
{
   atrHandle = iATR(_Symbol, PERIOD_M15, InpATRPeriod);
   emaHandle = iMA(_Symbol, PERIOD_H4, InpEMAPeriodH4, 0, MODE_EMA, PRICE_CLOSE);
   if(atrHandle == INVALID_HANDLE || emaHandle == INVALID_HANDLE)
      return INIT_FAILED;
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(InpSlippage);
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   if(atrHandle != INVALID_HANDLE) IndicatorRelease(atrHandle);
   if(emaHandle != INVALID_HANDLE) IndicatorRelease(emaHandle);
}

double NormalizedVolume()
{
   double mn = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double mx = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double st = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(st <= 0.0) st = mn;
   double v = MathFloor(InpLot / st) * st;
   if(v < mn) v = mn;
   if(v > mx) v = mx;
   return NormalizeDouble(v, 2);
}

int OurPositions()
{
   int n = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong t = PositionGetTicket(i);
      if(t == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if((long)PositionGetInteger(POSITION_MAGIC) != (long)InpMagic) continue;
      n++;
   }
   return n;
}

double ATRValue()
{
   double b[1];
   if(CopyBuffer(atrHandle, 0, 1, 1, b) != 1) return 0.0;
   return b[0];
}

int H4Bias()
{
   double e[1];
   if(CopyBuffer(emaHandle, 0, 1, 1, e) != 1) return 0;
   MqlRates r[];
   ArraySetAsSeries(r, true);
   if(CopyRates(_Symbol, PERIOD_H4, 1, 1, r) != 1) return 0;
   if(r[0].close > e[0]) return 1;
   if(r[0].close < e[0]) return -1;
   return 0;
}

bool SessionOK()
{
   if(!InpUseSession) return true;
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   return (dt.hour >= InpSessionStart && dt.hour < InpSessionEnd);
}

void OnTick()
{
   datetime bar = iTime(_Symbol, PERIOD_M15, 0);
   if(bar == lastBar) return;
   lastBar = bar;

   if(OurPositions() > 0) return;
   if(!SessionOK()) return;

   long spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   if(spread > InpMaxSpread) return;

   int bias = H4Bias();
   if(bias == 0) return;

   MqlRates r[];
   ArraySetAsSeries(r, true);
   int need = InpBreakoutBars + 1;
   if(CopyRates(_Symbol, PERIOD_M15, 1, need, r) != need) return;

   double close = r[0].close;
   double hi = r[1].high;
   double lo = r[1].low;
   for(int i = 2; i < need; i++)
   {
      if(r[i].high > hi) hi = r[i].high;
      if(r[i].low < lo) lo = r[i].low;
   }

   double atr = ATRValue();
   if(atr <= 0.0) return;

   long stops = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   double minDist = (double)stops * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double slDist = InpSL_ATR * atr;
   if(slDist < minDist) slDist = minDist;

   double vol = NormalizedVolume();

   if(bias > 0 && close > hi)
   {
      double sl = NormalizeDouble(close - slDist, _Digits);
      double tp = NormalizeDouble(close + InpTP_ATR * atr, _Digits);
      trade.Buy(vol, _Symbol, 0.0, sl, tp);
   }
   else if(bias < 0 && close < lo)
   {
      double sl = NormalizeDouble(close + slDist, _Digits);
      double tp = NormalizeDouble(close - InpTP_ATR * atr, _Digits);
      trade.Sell(vol, _Symbol, 0.0, sl, tp);
   }
}
