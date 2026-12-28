//+------------------------------------------------------------------+
//| TAI_XAU_v0.2.mq5 — TRADING_AI_PROJECT, XAUUSD only, M15 signals    |
//|                                                                   |
//| Strategies (selected with InpStrategy):                           |
//|  1 PULLBACK  : H1 trend (EMA50/EMA200 + close). M15 bar touches    |
//|                EMA(InpPbEma) and closes back on the trend side     |
//|                with a candle in the trend direction.              |
//|                SL = swing extreme of InpSwingBars bars +/- buffer. |
//|  2 LONDON_ORB: range of InpOrBars M15 bars from InpOrStartHour     |
//|                (server time). First M15 close outside the range    |
//|                (once per day) -> entry. SL = opposite side or mid. |
//|  TP = InpRR x risk. Time exit at InpCloseHour (server).           |
//|                                                                   |
//| SAFETY                                                            |
//|  * Runs only on DEMO accounts or in the Strategy Tester.          |
//|  * XAUUSD only. Risk per trade <= 0.5% (hard cap in TAI_Risk).    |
//|    If even the minimum lot (0.01) risks more -> no order.         |
//|  * Live/demo orders are sent ONLY if InpAutoTrade = true AND      |
//|    TAI_LIVE_AUTOTRADE_APPROVED is true at compile time. Until a   |
//|    strategy passes ACCEPTANCE_CRITERIA.md this stays false and    |
//|    the EA runs in PAPER mode: signals and virtual positions are   |
//|    journaled, nothing is sent to the server.                      |
//|  * Restart-safe: last processed bar, virtual position, daily      |
//|    counters and day/week equity are kept in GlobalVariables;      |
//|    existing positions of this magic are recovered, never doubled. |
//+------------------------------------------------------------------+
#property copyright "TRADING_AI_PROJECT"
#property version   "0.22"
#property description "TAI XAUUSD v0.2 — paper mode by default; demo/tester only"

#include <TAI\TAI_Risk.mqh>

#define TAI_LIVE_AUTOTRADE_APPROVED false   // see header: flip only after criteria are met AND owner approves

enum ENUM_TAI_STRAT
  {
   STRAT_PULLBACK   = 1,   // 1 H1 trend + M15 EMA pullback
   STRAT_LONDON_ORB = 2    // 2 London opening range breakout
  };

input group "General"
input ENUM_TAI_STRAT InpStrategy = STRAT_PULLBACK;
input bool   InpAutoTrade        = false;  // live/demo real orders (also needs compile-time approval)
input double InpRR               = 2.0;    // take profit in R
input double InpMaxSLPrice       = 15.0;   // max SL distance in price (USD/oz); 0.01 lot = 1 oz
input double InpMinSLPrice       = 1.5;    // min SL distance in price
input int    InpSessStart        = 10;     // server hour: first entry hour (S1)
input int    InpSessEnd          = 21;     // server hour: last entry hour (S1)
input int    InpCloseHour        = 23;     // server hour: close open trades (0 = off)

input group "S1 pullback"
input int    InpPbEma            = 20;
input int    InpSwingBars        = 5;
input double InpSlBufAtr         = 0.10;   // SL buffer, x ATR(14) M15

input group "S2 London ORB"
input int    InpOrStartHour      = 10;     // server hour (10 = 08:00 UTC in winter)
input int    InpOrBars           = 4;      // M15 bars in the range
input int    InpOrEndHour        = 18;     // last entry hour
input int    InpOrSlMode         = 1;      // 0 = opposite side, 1 = range middle
input bool   InpTrendFilter      = true;   // S2: trade only with the H1 trend

input group "Risk (hard limits in TAI_Risk.mqh)"
input double InpRiskPct          = 0.5;
input double InpMaxDailyLossPct  = 1.5;
input double InpMaxWeeklyLossPct = 3.0;
input int    InpMaxPositions     = 1;
input bool   InpCloseOnLimit     = true;
input int    InpMaxSpreadPts     = 50;     // 50 pts = 0.50 USD
input bool   InpNewsFilter       = true;   // live/demo only
input int    InpNewsMinsBefore   = 30;
input int    InpNewsMinsAfter    = 30;
input bool   InpNewsFailSafe     = true;
input bool   InpEmergencyStop    = false;
input long   InpMagic            = 2026006;

CTrade      g_trade;
CTaiRisk    g_risk;
CTaiJournal g_journal;
int  g_e50 = INVALID_HANDLE, g_e200 = INVALID_HANDLE, g_pb = INVALID_HANDLE, g_atr = INVALID_HANDLE;
bool g_live = false;          // true -> real orders (tester always true)
bool g_tester = false;

//--- persistent state ------------------------------------------------
string GvName(const string k) { return("TAI_" + IntegerToString(InpMagic) + "_" + k); }
double GvGet(const string k, const double def = 0) { return(GlobalVariableCheck(GvName(k)) ? GlobalVariableGet(GvName(k)) : def); }
// flush to disk on every change: GlobalVariables are otherwise written only at terminal exit,
// so a crash would lose the virtual position / last processed bar (found in the restart test 2026-12-28)
void   GvSet(const string k, const double v) { GlobalVariableSet(GvName(k), v); if(!g_tester) GlobalVariablesFlush(); }
void   GvAdd(const string k, const double v) { GvSet(k, GvGet(k) + v); }

void Log(const string ev, const string details)
  {
   // keep tester fast; failures and risk evidence are still written (TESTER_ journal, not during optimization)
   if(g_tester && ev != "ENTRY_FAILED" && ev != "SL_ADJUSTED" && ev != "SL_ADJUST_FAILED" && ev != "RISK_CHECK") return;
   g_journal.Write(ev, _Symbol, details);
  }

bool Buf(const int h, const int shift, double &v)
  {
   double b[];
   if(CopyBuffer(h, 0, shift, 1, b) != 1) return(false);
   v = b[0];
   return(v != EMPTY_VALUE);
  }

int ServerHour(const datetime t) { MqlDateTime s; TimeToStruct(t, s); return(s.hour); }
datetime DayStart(const datetime t) { return(t - (t % 86400)); }

int CountOwnPositions()
  {
   int n = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t != 0 && PositionGetInteger(POSITION_MAGIC) == InpMagic && PositionGetString(POSITION_SYMBOL) == _Symbol) n++;
     }
   return(n);
  }

//--- daily summary (restart-safe counters) -----------------------------
void DailyRollover()
  {
   if(g_tester) return;
   datetime today = DayStart(TimeCurrent());
   datetime d = (datetime)GvGet("cDay", 0);
   if(d == today) return;
   if(d != 0)
     {
      double realPl = 0; int realTrades = 0;
      if(HistorySelect(d, today))
         for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
           {
            ulong dl = HistoryDealGetTicket(i);
            if(HistoryDealGetInteger(dl, DEAL_MAGIC) != InpMagic) continue;
            long e = HistoryDealGetInteger(dl, DEAL_ENTRY);
            if(e != DEAL_ENTRY_OUT && e != DEAL_ENTRY_OUT_BY) continue;
            realTrades++;
            realPl += HistoryDealGetDouble(dl, DEAL_PROFIT) + HistoryDealGetDouble(dl, DEAL_SWAP) + HistoryDealGetDouble(dl, DEAL_COMMISSION);
           }
      g_journal.Write("DAILY_SUMMARY", _Symbol,
         StringFormat("day=%s mode=%s strategy=%d signals=%d skips=%d paper_opened=%d paper_closed=%d paper_R=%.2f paper_usd=%.2f real_closed=%d real_pl=%.2f errors=%d balance=%.2f equity=%.2f",
                      TimeToString(d, TIME_DATE), g_live ? "LIVE" : "PAPER", (int)InpStrategy,
                      (int)GvGet("cSig"), (int)GvGet("cSkip"), (int)GvGet("cPOpen"), (int)GvGet("cPClose"), GvGet("cPR"), GvGet("cPUsd"),
                      realTrades, realPl, (int)GvGet("cErr"), AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY)));
     }
   string keys[] = {"cSig", "cSkip", "cPOpen", "cPClose", "cPR", "cPUsd", "cErr"};
   for(int i = 0; i < ArraySize(keys); i++) GvSet(keys[i], 0);
   GvSet("cDay", (double)today);
  }

//--- paper (virtual) position ------------------------------------------
bool PaperOpen() { return(GvGet("vpDir") != 0); }

void PaperClose(const double price, const string reason)
  {
   double dir = GvGet("vpDir"), entry = GvGet("vpEntry"), sl0 = GvGet("vpSl0"), lots = GvGet("vpLots");
   double risk = MathAbs(entry - sl0);
   double r = (risk > 0) ? dir * (price - entry) / risk : 0;
   double usd = dir * (price - entry) * lots * SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE);
   Log("PAPER_EXIT", StringFormat("%s exit=%s entry=%s sl=%s tp=%s lots=%.2f R=%.2f usd=%.2f opened=%s reason=%s",
       dir > 0 ? "BUY" : "SELL", DoubleToString(price, _Digits), DoubleToString(entry, _Digits), DoubleToString(sl0, _Digits),
       DoubleToString(GvGet("vpTp"), _Digits), lots, r, usd, TimeToString((datetime)GvGet("vpTime"), TIME_DATE | TIME_MINUTES), reason));
   GvAdd("cPClose", 1); GvAdd("cPR", r); GvAdd("cPUsd", usd);
   GvSet("vpDir", 0);
  }

void PaperManage()
  {
   if(!PaperOpen()) return;
   double dir = GvGet("vpDir"), sl = GvGet("vpSl0"), tp = GvGet("vpTp");
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID), ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(dir > 0)
     {
      if(bid <= sl) { PaperClose(sl, "sl"); return; }      // conservative: fill at SL (gaps would be worse)
      if(bid >= tp) { PaperClose(tp, "tp"); return; }
     }
   else
     {
      if(ask >= sl) { PaperClose(sl, "sl"); return; }
      if(ask <= tp) { PaperClose(tp, "tp"); return; }
     }
   if(InpCloseHour > 0 && ServerHour(TimeCurrent()) >= InpCloseHour)
      PaperClose(dir > 0 ? bid : ask, "time");
  }

//--- real positions: time exit -----------------------------------------
void TimeExitReal()
  {
   if(InpCloseHour <= 0 || ServerHour(TimeCurrent()) < InpCloseHour) return;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t == 0 || PositionGetInteger(POSITION_MAGIC) != InpMagic || PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(!g_trade.PositionClose(t))
        { Log("CLOSE_FAILED", StringFormat("ticket=%I64u retcode=%u", t, g_trade.ResultRetcode())); GvAdd("cErr", 1); }
     }
  }

//--- signals -----------------------------------------------------------
int H1Trend()
  {
   double e50, e200;
   if(!Buf(g_e50, 1, e50) || !Buf(g_e200, 1, e200)) return(0);
   double c = iClose(_Symbol, PERIOD_H1, 1);
   if(e50 > e200 && c > e200) return(1);
   if(e50 < e200 && c < e200) return(-1);
   return(0);
  }

// returns +1 buy, -1 sell, 0 none; fills slPrice (absolute)
int SignalPullback(double &slPrice, string &info)
  {
   int hr = ServerHour(TimeCurrent());
   if(hr < InpSessStart || hr > InpSessEnd) return(0);
   int trend = H1Trend();
   if(trend == 0) return(0);
   double pb, atr;
   if(!Buf(g_pb, 1, pb) || !Buf(g_atr, 1, atr)) return(0);
   double o = iOpen(_Symbol, PERIOD_M15, 1), h = iHigh(_Symbol, PERIOD_M15, 1), l = iLow(_Symbol, PERIOD_M15, 1), c = iClose(_Symbol, PERIOD_M15, 1);
   if(trend > 0 && l <= pb && c > pb && c > o)
     {
      int lo = iLowest(_Symbol, PERIOD_M15, MODE_LOW, InpSwingBars, 1);
      if(lo < 0) return(0);
      slPrice = iLow(_Symbol, PERIOD_M15, lo) - InpSlBufAtr * atr;
      info = StringFormat("S1 BUY close=%s ema=%s atr=%s", DoubleToString(c, _Digits), DoubleToString(pb, _Digits), DoubleToString(atr, _Digits));
      return(1);
     }
   if(trend < 0 && h >= pb && c < pb && c < o)
     {
      int hi = iHighest(_Symbol, PERIOD_M15, MODE_HIGH, InpSwingBars, 1);
      if(hi < 0) return(0);
      slPrice = iHigh(_Symbol, PERIOD_M15, hi) + InpSlBufAtr * atr;
      info = StringFormat("S1 SELL close=%s ema=%s atr=%s", DoubleToString(c, _Digits), DoubleToString(pb, _Digits), DoubleToString(atr, _Digits));
      return(-1);
     }
   return(0);
  }

int SignalOrb(double &slPrice, string &info)
  {
   datetime t1 = iTime(_Symbol, PERIOD_M15, 1);
   datetime day = DayStart(t1);
   if((datetime)GvGet("orbDay") == day) return(0);                 // one breakout attempt per day
   datetime rs = day + InpOrStartHour * 3600, re = rs + InpOrBars * 900;
   if(t1 < re) return(0);
   if(ServerHour(TimeCurrent()) > InpOrEndHour) return(0);
   int s0 = iBarShift(_Symbol, PERIOD_M15, rs, true);
   if(s0 < 0) return(0);
   double rh = -DBL_MAX, rl = DBL_MAX; int cnt = 0;
   for(int s = s0; s > s0 - InpOrBars && s >= 1; s--)
     {
      datetime bt = iTime(_Symbol, PERIOD_M15, s);
      if(bt < rs || bt >= re) continue;
      rh = MathMax(rh, iHigh(_Symbol, PERIOD_M15, s)); rl = MathMin(rl, iLow(_Symbol, PERIOD_M15, s)); cnt++;
     }
   if(cnt < InpOrBars) return(0);
   double c = iClose(_Symbol, PERIOD_M15, 1);
   int dir = (c > rh) ? 1 : ((c < rl) ? -1 : 0);
   if(dir == 0) return(0);
   GvSet("orbDay", (double)day);
   if(InpTrendFilter && H1Trend() != dir)
     { info = "S2 breakout against H1 trend"; return(0); }
   double mid = (rh + rl) / 2;
   slPrice = (InpOrSlMode == 1) ? mid : (dir > 0 ? rl : rh);
   info = StringFormat("S2 %s close=%s range=%s-%s", dir > 0 ? "BUY" : "SELL", DoubleToString(c, _Digits), DoubleToString(rl, _Digits), DoubleToString(rh, _Digits));
   return(dir);
  }

// Slippage guard (found in the real-tick test 2026-12-28: max actual risk 0.587%).
// SL/TP are sent relative to the quoted price; if the fill is worse, the stop distance from the
// fill grows and so does the risk. Re-anchor SL/TP to the actual open price so the planned
// distance (and therefore risk <= InpRiskPct <= 0.5%) holds.
void ReanchorStops(const ENUM_ORDER_TYPE type, const double dist, double &fill, double &sl, double &tp)
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t == 0 || PositionGetInteger(POSITION_MAGIC) != InpMagic || PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      double open = PositionGetDouble(POSITION_PRICE_OPEN);
      double cur  = PositionGetDouble(POSITION_SL);
      if(open > 0) fill = open;
      if(cur > 0 && MathAbs(open - cur) <= dist + _Point) return;      // within plan
      double nsl = NormalizeDouble(type == ORDER_TYPE_BUY ? open - dist : open + dist, _Digits);
      double ntp = NormalizeDouble(type == ORDER_TYPE_BUY ? open + InpRR * dist : open - InpRR * dist, _Digits);
      bool ok = g_trade.PositionModify(t, nsl, ntp);
      if(!ok)
        {
         // could not tighten: the trade would break the risk cap -> close it
         Log("SL_ADJUST_FAILED", StringFormat("ticket=%I64u retcode=%u -> closing", t, g_trade.ResultRetcode()));
         g_trade.PositionClose(t);
         GvAdd("cErr", 1);
         return;
        }
      Log("SL_ADJUSTED", StringFormat("ticket=%I64u open=%s sl %s->%s tp->%s", t, DoubleToString(open, _Digits),
          DoubleToString(cur, _Digits), DoubleToString(nsl, _Digits), DoubleToString(ntp, _Digits)));
      sl = nsl; tp = ntp;
      return;
     }
  }

bool SendOrder(const ENUM_ORDER_TYPE type, const double lots, const double dist, double &fill, double &sl, double &tp)
  {
   for(int attempt = 0; attempt < 3; attempt++)
     {
      if(attempt > 0) Sleep(300);
      double e = (type == ORDER_TYPE_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
      sl = NormalizeDouble(type == ORDER_TYPE_BUY ? e - dist : e + dist, _Digits);
      tp = NormalizeDouble(type == ORDER_TYPE_BUY ? e + InpRR * dist : e - InpRR * dist, _Digits);
      bool ok = (type == ORDER_TYPE_BUY) ? g_trade.Buy(lots, _Symbol, 0, sl, tp, "TAI XAU v0.2")
                                         : g_trade.Sell(lots, _Symbol, 0, sl, tp, "TAI XAU v0.2");
      uint rc = g_trade.ResultRetcode();
      if(ok && (rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_PLACED))
        {
         fill = g_trade.ResultPrice();
         ReanchorStops(type, dist, fill, sl, tp);
         double riskPct = lots * MathAbs(fill - sl) * SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE) / AccountInfoDouble(ACCOUNT_BALANCE) * 100.0;
         Log("RISK_CHECK", StringFormat("open=%s sl=%s lots=%.2f risk_pct=%.4f cap=%.2f %s", DoubleToString(fill, _Digits),
             DoubleToString(sl, _Digits), lots, riskPct, TAI_HARD_MAX_RISK_PCT, riskPct > TAI_HARD_MAX_RISK_PCT + 1e-6 ? "OVER_CAP" : "ok"));
         return(true);
        }
      if(rc != TRADE_RETCODE_REQUOTE && rc != TRADE_RETCODE_PRICE_CHANGED && rc != TRADE_RETCODE_PRICE_OFF) break;
     }
   return(false);
  }

void Evaluate()
  {
   double slPrice = 0; string info = "";
   int dir = (InpStrategy == STRAT_PULLBACK) ? SignalPullback(slPrice, info) : SignalOrb(slPrice, info);
   if(dir == 0) { if(info != "") Log("SIGNAL_FILTERED", info); return; }
   GvAdd("cSig", 1);
   Log("SIGNAL", info);
   ENUM_ORDER_TYPE type = dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   string reason = "";
   double entry = dir > 0 ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double dist = dir * (entry - slPrice);
   if(CountOwnPositions() > 0 || PaperOpen())                      reason = "position already open";
   else if(!g_risk.CanOpenNew())                                    reason = "max positions (magic block)";
   else if(dist < InpMinSLPrice)                                    reason = StringFormat("SL %.2f < min %.2f", dist, InpMinSLPrice);
   else if(dist > InpMaxSLPrice)                                    reason = StringFormat("SL %.2f > max %.2f", dist, InpMaxSLPrice);
   else if(dist <= (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point) reason = "stops level";
   else if(!g_risk.SpreadOk(_Symbol, InpMaxSpreadPts))              reason = "spread";
   else if(InpNewsFilter && g_risk.NewsBlocked(_Symbol, InpNewsMinsBefore, InpNewsMinsAfter, InpNewsFailSafe)) reason = "news";
   if(reason != "") { GvAdd("cSkip", 1); Log("SKIP", reason); return; }

   double sl = NormalizeDouble(entry - dir * dist, _Digits);
   string why;
   double lots = g_risk.CalcLots(_Symbol, type, entry, sl, why);   // 0 when even 0.01 lot breaks the risk cap
   if(lots <= 0) { GvAdd("cSkip", 1); Log("SKIP_LOT", why); return; }

   if(!g_live)
     {
      double tp = NormalizeDouble(entry + dir * InpRR * dist, _Digits);
      GvSet("vpDir", dir); GvSet("vpEntry", entry); GvSet("vpSl0", sl); GvSet("vpTp", tp); GvSet("vpLots", lots); GvSet("vpTime", (double)TimeCurrent());
      GvAdd("cPOpen", 1);
      Log("PAPER_ENTRY", StringFormat("%s entry=%s sl=%s tp=%s lots=%.2f risk_usd=%.2f %s", dir > 0 ? "BUY" : "SELL",
          DoubleToString(entry, _Digits), DoubleToString(sl, _Digits), DoubleToString(tp, _Digits), lots,
          dist * lots * SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE), why));
      return;
     }
   double fill = 0, osl = 0, otp = 0;
   bool ok = SendOrder(type, lots, dist, fill, osl, otp);
   if(!ok) GvAdd("cErr", 1);
   Log(ok ? "ENTRY" : "ENTRY_FAILED", StringFormat("%s lots=%.2f fill=%s sl=%s tp=%s retcode=%u %s", dir > 0 ? "BUY" : "SELL", lots,
       DoubleToString(fill, _Digits), DoubleToString(osl, _Digits), DoubleToString(otp, _Digits), g_trade.ResultRetcode(), why));
  }

//--- events ------------------------------------------------------------
int OnInit()
  {
   g_tester = (bool)MQLInfoInteger(MQL_TESTER);
   if(!TaiIsDemoOrTester())
     {
      Alert("TAI XAU v0.2: REAL account detected. Runs only on DEMO or in the Strategy Tester. Stopped.");
      return(INIT_FAILED);
     }
   if(StringFind(_Symbol, "XAUUSD") != 0)
     {
      Alert("TAI XAU v0.2: XAUUSD only. Attached to ", _Symbol, ". Stopped.");
      return(INIT_FAILED);
     }
   if(InpRR <= 0 || InpMaxSLPrice <= InpMinSLPrice || InpSwingBars < 1 || InpOrBars < 1 || InpPbEma < 2)
      return(INIT_PARAMETERS_INCORRECT);
   g_live = g_tester || (InpAutoTrade && TAI_LIVE_AUTOTRADE_APPROVED);
   g_journal.Init(StringFormat("TAI_journal_%I64d.csv", InpMagic));
   g_trade.SetExpertMagicNumber(InpMagic);
   g_trade.SetDeviationInPoints(30);
   g_trade.SetTypeFillingBySymbol(_Symbol);
   if(!g_risk.Init(InpMagic, InpRiskPct, InpMaxDailyLossPct, InpMaxWeeklyLossPct, InpMaxPositions,
                   InpCloseOnLimit, GetPointer(g_journal), GetPointer(g_trade)))
      return(INIT_PARAMETERS_INCORRECT);
   g_e50  = iMA(_Symbol, PERIOD_H1, 50, 0, MODE_EMA, PRICE_CLOSE);
   g_e200 = iMA(_Symbol, PERIOD_H1, 200, 0, MODE_EMA, PRICE_CLOSE);
   g_pb   = iMA(_Symbol, PERIOD_M15, InpPbEma, 0, MODE_EMA, PRICE_CLOSE);
   g_atr  = iATR(_Symbol, PERIOD_M15, 14);
   if(g_e50 == INVALID_HANDLE || g_e200 == INVALID_HANDLE || g_pb == INVALID_HANDLE || g_atr == INVALID_HANDLE)
      return(INIT_FAILED);
   if(InpEmergencyStop) GlobalVariableSet(TAI_EMERGENCY_GV, 1);
   if(g_tester)
     {
      // tester has its own GlobalVariables, but clear ours so every pass starts clean
      GlobalVariablesDeleteAll("TAI_" + IntegerToString(InpMagic) + "_");
      return(INIT_SUCCEEDED);
     }
   if(InpAutoTrade && !TAI_LIVE_AUTOTRADE_APPROVED)
      Log("AUTOTRADE_BLOCKED", "InpAutoTrade=true but strategy not approved (TAI_LIVE_AUTOTRADE_APPROVED=false): PAPER mode");
   ENUM_ACCOUNT_TRADE_MODE am = (ENUM_ACCOUNT_TRADE_MODE)AccountInfoInteger(ACCOUNT_TRADE_MODE);
   Log("INIT", StringFormat("v0.2 strategy=%d mode=%s risk=%.2f%% rr=%.2f maxSL=%.2f account=%s balance=%.2f lastBar=%s paper_open=%d own_positions=%d",
       (int)InpStrategy, g_live ? "LIVE" : "PAPER", InpRiskPct, InpRR, InpMaxSLPrice, am == ACCOUNT_TRADE_MODE_DEMO ? "DEMO" : "OTHER",
       AccountInfoDouble(ACCOUNT_BALANCE), TimeToString((datetime)GvGet("lastBar"), TIME_DATE | TIME_MINUTES), PaperOpen() ? 1 : 0, CountOwnPositions()));
   if(PaperOpen())
      Log("RECOVERED_PAPER", StringFormat("dir=%d entry=%s sl=%s tp=%s", (int)GvGet("vpDir"), DoubleToString(GvGet("vpEntry"), _Digits),
          DoubleToString(GvGet("vpSl0"), _Digits), DoubleToString(GvGet("vpTp"), _Digits)));
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t == 0 || PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
      Log("RECOVERED_POSITION", StringFormat("ticket=%I64u %s vol=%.2f open=%s sl=%s tp=%s", t,
          PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? "BUY" : "SELL", PositionGetDouble(POSITION_VOLUME),
          DoubleToString(PositionGetDouble(POSITION_PRICE_OPEN), _Digits), DoubleToString(PositionGetDouble(POSITION_SL), _Digits),
          DoubleToString(PositionGetDouble(POSITION_TP), _Digits)));
      if(PositionGetDouble(POSITION_SL) <= 0)
        { Log("WARNING", StringFormat("recovered position %I64u has no SL", t)); GvAdd("cErr", 1); }
     }
   DailyRollover();
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   if(g_e50 != INVALID_HANDLE)  IndicatorRelease(g_e50);
   if(g_e200 != INVALID_HANDLE) IndicatorRelease(g_e200);
   if(g_pb != INVALID_HANDLE)   IndicatorRelease(g_pb);
   if(g_atr != INVALID_HANDLE)  IndicatorRelease(g_atr);
   if(!g_tester)
     {
      GlobalVariablesFlush();
      Log("DEINIT", StringFormat("reason=%d", reason));
     }
  }

void OnTick()
  {
   DailyRollover();
   bool canTrade = g_risk.Update(_Symbol);         // also enforces daily/weekly halts and emergency stop
   PaperManage();
   TimeExitReal();
   datetime bar = iTime(_Symbol, PERIOD_M15, 0);
   if(bar == 0 || (datetime)GvGet("lastBar") >= bar) return;   // each M15 bar evaluated once, also across restarts
   GvSet("lastBar", (double)bar);
   if(!g_tester)
      Log("HEARTBEAT", StringFormat("bid=%s ask=%s spread=%d day_loss=%.2f%% week_loss=%.2f%% paper_open=%d own_positions=%d",
          DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_BID), _Digits), DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_ASK), _Digits),
          (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD), g_risk.DayLossPct(), g_risk.WeekLossPct(), PaperOpen() ? 1 : 0, CountOwnPositions()));
   if(!canTrade) return;
   if(!g_risk.EnvironmentOk(_Symbol) && !(!g_live && TerminalInfoInteger(TERMINAL_CONNECTED))) return;  // paper mode does not need Algo Trading button
   Evaluate();
  }

void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
  {
   if(g_tester || trans.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(!HistoryDealSelect(trans.deal)) return;
   if(HistoryDealGetInteger(trans.deal, DEAL_MAGIC) != InpMagic) return;
   long e = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   Log(e == DEAL_ENTRY_IN ? "DEAL_IN" : "EXIT", StringFormat("deal=%I64u price=%s vol=%.2f profit=%.2f commission=%.2f swap=%.2f reason=%d",
       trans.deal, DoubleToString(HistoryDealGetDouble(trans.deal, DEAL_PRICE), _Digits), HistoryDealGetDouble(trans.deal, DEAL_VOLUME),
       HistoryDealGetDouble(trans.deal, DEAL_PROFIT), HistoryDealGetDouble(trans.deal, DEAL_COMMISSION),
       HistoryDealGetDouble(trans.deal, DEAL_SWAP), (int)HistoryDealGetInteger(trans.deal, DEAL_REASON)));
  }

double OnTester()
  {
   double pf = TesterStatistics(STAT_PROFIT_FACTOR), n = TesterStatistics(STAT_TRADES), dd = TesterStatistics(STAT_EQUITY_DDREL_PERCENT);
   if(n < 30) return(0);
   return(pf * MathSqrt(n) / (1.0 + dd));
  }
