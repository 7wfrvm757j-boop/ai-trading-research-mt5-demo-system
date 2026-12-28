//+------------------------------------------------------------------+
//| TAI_XAU_Lab.mq5 - TESTER ONLY. Screens fast intraday entries.    |
//| 1 fade of the 2h high/low (both sides)   2 same, trend side only |
//| 3 break of the 2h high/low, trend side, on touch                 |
//| 4 sweep of the 2h high/low, M1 close back inside (both sides)    |
//| 5 same, trend side only                                          |
//| 6 pullback to M5 EMA20 that holds, trend side                    |
//| 7 stretch 2.5 ATR from M5 EMA20, M1 reversal bar                 |
//| 8 impulse bar, then limit at 50% retrace, impulse direction      |
//| Modes 9-12: stop from the pattern, target = InpTP * stop          |
//| 9 M15 false break of the Asia range (00-09 server)               |
//| 10 M15 false break of the London range (10:00-16:30)             |
//| 11 M15 false break of the 24h high/low                           |
//| 12 15-min opening range retest at 03,09,10,15:30,16:30 server    |
//| Modes 13-15: InpSL and InpTP are USD of price. Impulse = 5 M1    |
//| bars moving InpImp * M5 ATR, checked once a minute.              |
//| 13 enter at once in the impulse direction                        |
//| 14 same direction after a 30-60% pullback that turns back        |
//| 15 against the impulse once an M1 bar turns back                 |
//| 16 M5 engulfing bar with the M5 EMA50/200 trend, stop behind the |
//|    bar, target = InpTP * stop                                    |
//+------------------------------------------------------------------+
#property copyright "TRADING_AI demo research"
#property version   "0.40"
#property strict
#include <Trade\Trade.mqh>
input int    InpMode      = 1;
input double InpSL        = 1.0;    // stop, M15 ATR
input double InpTP        = 1.0;    // target, M15 ATR
input double InpRiskUsd   = 15.0;
input double InpMaxLot    = 0.10;
input int    InpMaxTrades = 10;
input double InpDayLoss   = 60.0;   // USD, stop for the day
input int    InpCool      = 3;      // M5 bars between trades
input int    InpMaxBars   = 24;     // time exit, M5 bars
input int    InpStartHour = 3;
input int    InpEndHour   = 21;

input double InpImp       = 1.5;    // modes 13-15: impulse size, M5 ATR

CTrade g_tr; int hA5, hA15, hE20, hE50, hE200, hF50, hF200;
datetime g_b5 = 0, g_b1 = 0, g_out = 0; int g_day = -1, g_n = 0, g_bias = 0; double g_start = 0;
double g_hh = 0, g_ll = 0, g_a5 = 0, g_a15 = 0, g_ema = 0, g_lim = 0; int g_limDir = 0; datetime g_limEnd = 0; bool g_ok = false;

double B(const int h, const int s) { double v[1]; return(CopyBuffer(h, 0, s, 1, v) == 1 ? v[0] : 0); }

int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER) || _Symbol != "XAUUSD") { Print("tester + XAUUSD only"); return(INIT_FAILED); }
   hA5 = iATR(_Symbol, PERIOD_M5, 14); hA15 = iATR(_Symbol, PERIOD_M15, 14); hE20 = iMA(_Symbol, PERIOD_M5, 20, 0, MODE_EMA, PRICE_CLOSE);
   hE50 = iMA(_Symbol, PERIOD_M15, 50, 0, MODE_EMA, PRICE_CLOSE); hE200 = iMA(_Symbol, PERIOD_M15, 200, 0, MODE_EMA, PRICE_CLOSE);
   hF50 = iMA(_Symbol, PERIOD_M5, 50, 0, MODE_EMA, PRICE_CLOSE); hF200 = iMA(_Symbol, PERIOD_M5, 200, 0, MODE_EMA, PRICE_CLOSE);
   return(INIT_SUCCEEDED);
  }

void Go(const int d)
  {
   double a = SymbolInfoDouble(_Symbol, SYMBOL_ASK), b = SymbolInfoDouble(_Symbol, SYMBOL_BID), e = d > 0 ? a : b;
   double sd = MathMax(1.5, InpSL * g_a15), td = InpTP * g_a15;
   double lot = MathMin(InpMaxLot, MathFloor(InpRiskUsd / ((sd + a - b) * 100.0) * 100.0 + 1e-9) / 100.0);
   if(lot < 0.01 || a - b > 0.40) return;
   double sl = NormalizeDouble(e - d * sd, 2), tp = NormalizeDouble(e + d * td, 2);
   if(d > 0 ? g_tr.Buy(lot, _Symbol, 0, sl, tp) : g_tr.Sell(lot, _Symbol, 0, sl, tp)) { g_n++; g_limDir = 0; }
  }

void GoSL(const int d, double sl)
  {
   double a = SymbolInfoDouble(_Symbol, SYMBOL_ASK), b = SymbolInfoDouble(_Symbol, SYMBOL_BID), e = d > 0 ? a : b, sd = (e - sl) * d;
   if(sd < 0 || a - b > 0.40) return;
   sd = MathMax(1.5, sd);
   double lot = MathMin(InpMaxLot, MathFloor(InpRiskUsd / ((sd + a - b) * 100.0) * 100.0 + 1e-9) / 100.0);
   if(lot < 0.01) return;
   sl = NormalizeDouble(e - d * sd, 2); double tp = NormalizeDouble(e + d * InpTP * sd, 2);
   if(d > 0 ? g_tr.Buy(lot, _Symbol, 0, sl, tp) : g_tr.Sell(lot, _Symbol, 0, sl, tp)) g_n++;
  }

bool Range(const datetime from, const datetime to, double &hi, double &lo)   // [from, to) on M5
  {
   MqlRates q[]; int n = CopyRates(_Symbol, PERIOD_M5, from, to - 1, q); if(n < 3) return(false);
   hi = q[0].high; lo = q[0].low; for(int i = 1; i < n; i++) { hi = MathMax(hi, q[i].high); lo = MathMin(lo, q[i].low); }
   return(true);
  }

void Levels()                                    // modes 9..12, once per new M5 bar
  {
   datetime now = g_b5, day = now - now % 86400; double hi = 0, lo = 0;
   if(InpMode == 12)
     {
      int op[5] = {10800, 32400, 36000, 55800, 59400};
      for(int k = 0; k < 5; k++)
        {
         datetime o = day + op[k]; MqlRates q[]; ArraySetAsSeries(q, false);
         if(now < o + 1500 || now > o + 10800) continue;
         int n = CopyRates(_Symbol, PERIOD_M5, o, now - 1, q);
         if(n < 5 || q[0].time != o) continue;
         hi = MathMax(q[0].high, MathMax(q[1].high, q[2].high)); lo = MathMin(q[0].low, MathMin(q[1].low, q[2].low));
         int brk = 0;
         for(int i = 3; i < n; i++)
           {
            int sg = (brk > 0 && q[i].low <= hi + 0.1 * g_a5 && q[i].close > hi) ? 1 : (brk < 0 && q[i].high >= lo - 0.1 * g_a5 && q[i].close < lo) ? -1 : 0;
            if(sg != 0) { if(i == n - 1) { GoSL(sg, (hi + lo) / 2.0); return; } break; }
            brk = q[i].close > hi ? 1 : q[i].close < lo ? -1 : 0;
           }
        }
      return;
     }
   if(now % 900 != 0) return;
   MqlRates b[]; if(CopyRates(_Symbol, PERIOD_M15, 1, 1, b) != 1) return;
   bool ok = false;
   if(InpMode == 9)  ok = b[0].time >= day + 32400 && Range(day, day + 32400, hi, lo);
   if(InpMode == 10) ok = b[0].time >= day + 59400 && Range(day + 36000, day + 59400, hi, lo);
   if(InpMode == 11) ok = Range(b[0].time - 86400, b[0].time, hi, lo);
   if(!ok) return;
   if(b[0].high > hi && b[0].close < hi && b[0].open < hi) GoSL(-1, b[0].high + 0.1 * g_a15);
   else if(b[0].low < lo && b[0].close > lo && b[0].open > lo) GoSL(1, b[0].low - 0.1 * g_a15);
  }

// state of the latest impulse: direction, start, extreme, expiry
int g_impDir = 0; double g_impA = 0, g_impB = 0; datetime g_impEnd = 0;
void GoUsd(const int d)
  {
   double a = SymbolInfoDouble(_Symbol, SYMBOL_ASK), b = SymbolInfoDouble(_Symbol, SYMBOL_BID), e = d > 0 ? a : b;
   double lot = MathMin(InpMaxLot, MathFloor(InpRiskUsd / ((InpSL + a - b) * 100.0) * 100.0 + 1e-9) / 100.0);
   if(lot < 0.01 || a - b > 0.40) return;
   double sl = NormalizeDouble(e - d * InpSL, 2), tp = NormalizeDouble(e + d * InpTP, 2);
   if(d > 0 ? g_tr.Buy(lot, _Symbol, 0, sl, tp) : g_tr.Sell(lot, _Symbol, 0, sl, tp)) { g_n++; g_impDir = 0; }
  }

void Impulse(const bool can)                     // once per new M1 bar
  {
   MqlRates m[]; ArraySetAsSeries(m, true);
   if(CopyRates(_Symbol, PERIOD_M1, 1, 6, m) != 6 || g_a5 <= 0) return;
   if(g_impDir != 0 && TimeCurrent() > g_impEnd) g_impDir = 0;
   double mv = m[0].close - m[4].open; bool fresh = false;
   if(MathAbs(mv) >= InpImp * g_a5)
     {
      int d = mv > 0 ? 1 : -1;
      if(d != g_impDir) { g_impA = m[4].open; g_impB = m[0].close; fresh = true; }
      g_impDir = d; g_impEnd = TimeCurrent() + 1200;
     }
   if(g_impDir == 0) return;
   for(int i = 0; i < 5; i++) g_impB = g_impDir > 0 ? MathMax(g_impB, m[i].high) : MathMin(g_impB, m[i].low);
   if(!can) return;
   double len = MathAbs(g_impB - g_impA), back = MathAbs(g_impB - m[0].close); int d = g_impDir;
   bool with = (m[0].close - m[0].open) * d > 0;
   if(len <= 0) return;
   if(InpMode == 13 && fresh) GoUsd(d);
   if(InpMode == 14 && !fresh && with && back >= 0.3 * len && back <= 0.6 * len) GoUsd(d);
   if(InpMode == 15 && !fresh && !with && back <= 0.4 * len && (d > 0 ? m[0].close < m[1].low : m[0].close > m[1].high)) GoUsd(-d);
  }

void OnTick()
  {
   datetime b1 = iTime(_Symbol, PERIOD_M1, 0); bool new1 = b1 != g_b1; g_b1 = b1;
   bool pos = PositionSelect(_Symbol);
   if(pos)
     {
      if(new1 && TimeCurrent() - (datetime)PositionGetInteger(POSITION_TIME) >= InpMaxBars * 300) g_tr.PositionClose(_Symbol);
      g_out = TimeCurrent();
     }
   if(new1 && iTime(_Symbol, PERIOD_M5, 0) != g_b5)
     {
      g_b5 = iTime(_Symbol, PERIOD_M5, 0);
      MqlDateTime dt; TimeToStruct(TimeCurrent(), dt);
      if(dt.day_of_year != g_day) { g_day = dt.day_of_year; g_n = 0; g_start = AccountInfoDouble(ACCOUNT_BALANCE); }
      g_a5 = B(hA5, 1); g_a15 = B(hA15, 1); g_ema = B(hE20, 1); double e50 = B(hE50, 1), e200 = B(hE200, 1);
      MqlRates r[]; ArraySetAsSeries(r, true);
      g_ok = CopyRates(_Symbol, PERIOD_M5, 1, 25, r) == 25 && g_a15 > 0 && e200 > 0 && dt.hour >= InpStartHour && dt.hour < InpEndHour
             && g_n < InpMaxTrades && AccountInfoDouble(ACCOUNT_BALANCE) - g_start > -InpDayLoss;
      if(!g_ok) return;
      g_bias = (e50 > e200 && r[0].close > e50) ? 1 : (e50 < e200 && r[0].close < e50) ? -1 : 0;
      int from = (InpMode == 4 || InpMode == 5) ? 1 : 0;        // sweep levels exclude the newest bar
      g_hh = r[from].high; g_ll = r[from].low;
      for(int i = from + 1; i < from + 24; i++) { g_hh = MathMax(g_hh, r[i].high); g_ll = MathMin(g_ll, r[i].low); }
      if(InpMode >= 9 && InpMode <= 12) { if(!pos && TimeCurrent() - g_out >= InpCool * 300) Levels(); return; }
      if(InpMode == 16)
        {
         if(pos) return;
         double f50 = B(hF50, 1), f200 = B(hF200, 1), rg = r[0].high - r[0].low;
         if(rg < 0.8 * g_a5) return;
         if(f50 > f200 && r[0].close > f50 && r[0].close > r[0].open && r[1].close < r[1].open && r[0].close >= r[1].open && r[0].open <= r[1].close + 0.3 * g_a5) GoSL(1, r[0].low - 0.1 * g_a5);
         if(f50 < f200 && r[0].close < f50 && r[0].close < r[0].open && r[1].close > r[1].open && r[0].close <= r[1].open && r[0].open >= r[1].close - 0.3 * g_a5) GoSL(-1, r[0].high + 0.1 * g_a5 + SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID));
         return;
        }
      if(InpMode < 13)
        {
      if(InpMode == 6 && !pos && TimeCurrent() - g_out >= InpCool * 300 && g_bias != 0)
        {
         double body = (r[0].close - r[0].open) * g_bias;
         bool touch = g_bias > 0 ? (r[0].low <= g_ema && r[0].close > g_ema) : (r[0].high >= g_ema && r[0].close < g_ema);
         if(touch && body > 0.2 * g_a5) Go(g_bias);
        }
      if(InpMode == 8)
        {
         double rg = r[0].high - r[0].low, bd = r[0].close - r[0].open;
         if(rg >= 1.8 * B(hA5, 2) && MathAbs(bd) >= 0.6 * rg) { g_limDir = bd > 0 ? 1 : -1; g_lim = (r[0].high + r[0].low) / 2.0; g_limEnd = TimeCurrent() + 1800; }
        }
        }
     }
   if(InpMode == 16) return;
   if(InpMode >= 13)
     {
      if(new1) Impulse(g_ok && !pos && g_n < InpMaxTrades && TimeCurrent() - g_out >= InpCool * 300);
      return;
     }
   if(InpMode >= 9 || !g_ok || pos || TimeCurrent() - g_out < InpCool * 300) return;
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK), bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(InpMode <= 3)
     {
      int s = InpMode == 3 ? -1 : 1, d = bid >= g_hh ? -s : ask <= g_ll ? s : 0;
      if(d != 0 && (InpMode == 1 || d == g_bias)) { Go(d); g_ok = false; }          // one try per M5 bar
     }
   if(InpMode == 8 && g_limDir != 0)
     {
      if(TimeCurrent() > g_limEnd) g_limDir = 0;
      else if(g_limDir > 0 ? ask <= g_lim : bid >= g_lim) Go(g_limDir);
     }
   if(new1 && (InpMode == 4 || InpMode == 5 || InpMode == 7))
     {
      MqlRates m[]; ArraySetAsSeries(m, true);
      if(CopyRates(_Symbol, PERIOD_M1, 1, 5, m) != 5) return;
      double mh = m[0].high, ml = m[0].low; for(int i = 1; i < 5; i++) { mh = MathMax(mh, m[i].high); ml = MathMin(ml, m[i].low); }
      int d = 0;
      if(InpMode == 7) d = (mh > g_ema + 2.5 * g_a5 && m[0].close < m[1].low) ? -1 : (ml < g_ema - 2.5 * g_a5 && m[0].close > m[1].high) ? 1 : 0;
      else d = (mh > g_hh && m[0].close < g_hh && m[0].close < m[0].open) ? -1 : (ml < g_ll && m[0].close > g_ll && m[0].close > m[0].open) ? 1 : 0;
      if(d != 0 && (InpMode != 5 || d == g_bias)) Go(d);
     }
  }
