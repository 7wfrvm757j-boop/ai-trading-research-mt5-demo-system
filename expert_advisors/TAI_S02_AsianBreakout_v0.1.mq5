//+------------------------------------------------------------------+
//| TAI_S02_AsianBreakout_v0.1.mq5                                    |
//| TRADING_AI_PROJECT — candidate strategy S02 (TEST HARNESS)         |
//|                                                                   |
//| STATUS: NOT APPROVED FOR DEMO FORWARD TEST. This EA exists so the |
//| candidate can be backtested in the MT5 Strategy Tester. It may    |
//| be attached to a demo chart only after it passes the criteria in  |
//| backtests/ACCEPTANCE_CRITERIA.md. It refuses real accounts.       |
//|                                                                   |
//| Rules (strategies/S02_asian_range_breakout.md):                   |
//|  1. Asian range = high/low of M15 bars in [RangeStart, RangeEnd)  |
//|     server time. MetaQuotes-Demo server = UTC+2 (winter).         |
//|  2. Range height must be within [MinRangeD1ATR, MaxRangeD1ATR]    |
//|     times D1 ATR(14) of the previous day.                         |
//|  3. Between RangeEnd and TradeEnd, on a CLOSED M15 bar:           |
//|     close > high + buffer -> BUY ; close < low - buffer -> SELL.  |
//|  4. SL = opposite side of the range. TP = RR x risk.              |
//|  5. One trade per symbol per day. Force-close at CloseHour.       |
//+------------------------------------------------------------------+
#property copyright "TRADING_AI_PROJECT"
#property version   "0.10"
#property description "S02 Asian range breakout — test harness, demo/tester only"

#include <TAI\TAI_Risk.mqh>

//--- strategy inputs (server time hours)
input group "S02 strategy"
input int    InpRangeStartHour  = 2;     // Asian range start (server hour) = 00:00 UTC
input int    InpRangeEndHour    = 9;     // Asian range end (server hour)   = 07:00 UTC
input int    InpTradeEndHour    = 13;    // last entry hour (server)        = 11:00 UTC
input int    InpCloseHour       = 22;    // force close (server hour)
input double InpBufferATR       = 0.10;  // breakout buffer, x M15 ATR(14)
input double InpMinRangeD1ATR   = 0.15;  // min range / D1 ATR
input double InpMaxRangeD1ATR   = 0.60;  // max range / D1 ATR
input double InpRR              = 1.5;   // take profit in R

input group "Risk (hard limits in TAI_Risk.mqh)"
input double InpRiskPct         = 0.25;  // risk per trade, % of balance (max 0.5)
input double InpMaxDailyLossPct = 1.5;   // daily equity loss limit, %
input double InpMaxWeeklyLossPct= 3.0;   // weekly equity loss limit, %
input int    InpMaxPositions    = 3;     // max open positions (all TAI EAs)
input bool   InpCloseOnLimit    = true;  // close positions when a loss limit is hit
input int    InpMaxSpreadPts    = 25;    // max spread in points (set per symbol!)
input double InpBreakEvenR      = 1.0;   // move SL to break-even at +R (0 = off)
input double InpTrailStartR     = 0.0;   // start ATR trailing at +R (0 = off)
input double InpTrailATR        = 2.0;   // trailing distance, x M15 ATR
input bool   InpNewsFilter      = true;  // block entries around high-impact news (live/demo only)
input int    InpNewsMinsBefore  = 30;
input int    InpNewsMinsAfter   = 30;
input bool   InpNewsFailSafe    = true;  // block if calendar is unavailable
input bool   InpEmergencyStop   = false; // true = close everything and stop
input long   InpMagic           = 2026002;

CTrade      g_trade;
CTaiRisk    g_risk;
CTaiJournal g_journal;
int         g_atrM15 = INVALID_HANDLE;
int         g_atrD1  = INVALID_HANDLE;
datetime    g_lastBar = 0;
datetime    g_tradedDay = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   if(!TaiIsDemoOrTester())
     {
      Alert("TAI EA: REAL account detected. This EA runs only on DEMO or in the Strategy Tester. Stopped.");
      return(INIT_FAILED);
     }
   if(InpRangeStartHour < 0 || InpRangeEndHour <= InpRangeStartHour || InpTradeEndHour <= InpRangeEndHour ||
      InpCloseHour <= InpTradeEndHour || InpCloseHour > 24 || InpRR <= 0)
      return(INIT_PARAMETERS_INCORRECT);

   g_journal.Init(StringFormat("TAI_journal_%I64d.csv", InpMagic));
   g_trade.SetExpertMagicNumber(InpMagic);
   g_trade.SetDeviationInPoints(10);
   g_trade.SetTypeFillingBySymbol(_Symbol);
   if(!g_risk.Init(InpMagic, InpRiskPct, InpMaxDailyLossPct, InpMaxWeeklyLossPct, InpMaxPositions,
                   InpCloseOnLimit, GetPointer(g_journal), GetPointer(g_trade)))
      return(INIT_PARAMETERS_INCORRECT);

   g_atrM15 = iATR(_Symbol, PERIOD_M15, 14);
   g_atrD1  = iATR(_Symbol, PERIOD_D1, 14);
   if(g_atrM15 == INVALID_HANDLE || g_atrD1 == INVALID_HANDLE)
      return(INIT_FAILED);
   if(InpEmergencyStop)
      GlobalVariableSet(TAI_EMERGENCY_GV, 1);
   g_journal.Write("INIT", _Symbol, StringFormat("v0.1 risk=%.2f%% demo_or_tester=%d", InpRiskPct, TaiIsDemoOrTester()));
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   if(g_atrM15 != INVALID_HANDLE) IndicatorRelease(g_atrM15);
   if(g_atrD1  != INVALID_HANDLE) IndicatorRelease(g_atrD1);
   g_journal.Write("DEINIT", _Symbol, StringFormat("reason=%d", reason));
  }

//+------------------------------------------------------------------+
bool ReadBuffer(const int handle, const int shift, double &v)
  {
   double b[];
   if(CopyBuffer(handle, 0, shift, 1, b) != 1) return(false);
   v = b[0];
   return(true);
  }

int ServerHour(const datetime t) { return((int)((t % 86400) / 3600)); }

//+------------------------------------------------------------------+
void OnTick()
  {
   if(!g_risk.Update(_Symbol))
      return;                                       // halted (loss limit or emergency)
   TaiManagePositions(g_trade, InpMagic, _Symbol, InpBreakEvenR, InpTrailStartR, InpTrailATR, g_atrM15);

   datetime now = TimeCurrent();
   datetime day = now - (now % 86400);
   //--- force close at CloseHour
   if(ServerHour(now) >= InpCloseHour)
     {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong t = PositionGetTicket(i);
         if(t != 0 && PositionGetInteger(POSITION_MAGIC) == InpMagic && PositionGetString(POSITION_SYMBOL) == _Symbol)
            if(g_trade.PositionClose(t))
               g_journal.Write("TIME_EXIT", _Symbol, "");
        }
     }

   //--- act once per new M15 bar
   datetime bar = iTime(_Symbol, PERIOD_M15, 0);
   if(bar == 0 || bar == g_lastBar) return;
   g_lastBar = bar;

   int h = ServerHour(now);
   if(h < InpRangeEndHour || h >= InpTradeEndHour) return;    // session filter
   if(g_tradedDay == day) return;                              // one trade per day
   if(!g_risk.EnvironmentOk(_Symbol)) return;

   //--- Asian range from M15 bars [start, end)
   MqlRates r[];
   datetime from = day + InpRangeStartHour * 3600;
   datetime to   = day + InpRangeEndHour * 3600 - 1;
   int n = CopyRates(_Symbol, PERIOD_M15, from, to, r);
   int expected = (InpRangeEndHour - InpRangeStartHour) * 4;
   if(n < (int)(expected * 0.8)) return;                       // incomplete data (e.g. Monday gap)
   double hi = r[0].high, lo = r[0].low;
   for(int i = 1; i < n; i++) { hi = MathMax(hi, r[i].high); lo = MathMin(lo, r[i].low); }

   double atr15, atrD1;
   if(!ReadBuffer(g_atrM15, 1, atr15) || !ReadBuffer(g_atrD1, 1, atrD1) || atrD1 <= 0) return;
   double range = hi - lo;
   if(range < InpMinRangeD1ATR * atrD1 || range > InpMaxRangeD1ATR * atrD1) return;

   double close1 = iClose(_Symbol, PERIOD_M15, 1);
   double buf = InpBufferATR * atr15;
   ENUM_ORDER_TYPE type = ORDER_TYPE_BUY;
   if(close1 > hi + buf)      type = ORDER_TYPE_BUY;
   else if(close1 < lo - buf) type = ORDER_TYPE_SELL;
   else return;

   //--- filters that must be logged when they block a valid signal
   string side = (type == ORDER_TYPE_BUY) ? "BUY" : "SELL";
   if(!g_risk.CanOpenNew())                     { g_journal.Write("SKIP_MAX_POSITIONS", _Symbol, side); g_tradedDay = day; return; }
   if(!g_risk.SpreadOk(_Symbol, InpMaxSpreadPts)) { g_journal.Write("SKIP_SPREAD", _Symbol, side); return; }
   if(InpNewsFilter && g_risk.NewsBlocked(_Symbol, InpNewsMinsBefore, InpNewsMinsAfter, InpNewsFailSafe))
     { g_journal.Write("SKIP_NEWS", _Symbol, side); return; }

   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   double entry = (type == ORDER_TYPE_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sl = NormalizeDouble((type == ORDER_TYPE_BUY) ? lo : hi, digits);
   double risk = MathAbs(entry - sl);
   double tp = NormalizeDouble((type == ORDER_TYPE_BUY) ? entry + InpRR * risk : entry - InpRR * risk, digits);
   double stops = (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point;
   if(risk <= stops) { g_journal.Write("SKIP_STOPS_LEVEL", _Symbol, side); return; }

   string why;
   double lots = g_risk.CalcLots(_Symbol, type, entry, sl, why);
   if(lots <= 0) { g_journal.Write("SKIP_LOT", _Symbol, side + " " + why); g_tradedDay = day; return; }

   bool ok = false;
   for(int attempt = 0; attempt < 3 && !ok; attempt++)
     {
      if(attempt > 0)
        {
         Sleep(500);
         entry = (type == ORDER_TYPE_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
         tp = NormalizeDouble((type == ORDER_TYPE_BUY) ? entry + InpRR * MathAbs(entry - sl) : entry - InpRR * MathAbs(entry - sl), digits);
        }
      ok = (type == ORDER_TYPE_BUY) ? g_trade.Buy(lots, _Symbol, 0, sl, tp, "TAI S02 v0.1")
                                    : g_trade.Sell(lots, _Symbol, 0, sl, tp, "TAI S02 v0.1");
      uint rc = g_trade.ResultRetcode();
      if(!ok && rc != TRADE_RETCODE_REQUOTE && rc != TRADE_RETCODE_PRICE_CHANGED && rc != TRADE_RETCODE_PRICE_OFF)
         break;                                      // non-retryable error
     }
   g_journal.Write(ok ? "ENTRY" : "ENTRY_FAILED", _Symbol,
                   StringFormat("%s lots=%.2f signal_close=%s fill=%s sl=%s tp=%s retcode=%u %s",
                                side, lots, DoubleToString(close1, digits), DoubleToString(g_trade.ResultPrice(), digits),
                                DoubleToString(sl, digits), DoubleToString(tp, digits), g_trade.ResultRetcode(), why));
   g_tradedDay = day;
  }

//+------------------------------------------------------------------+
//| Log every deal of this EA (fills, SL/TP exits) to the journal     |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(!HistoryDealSelect(trans.deal)) return;
   if(HistoryDealGetInteger(trans.deal, DEAL_MAGIC) != InpMagic) return;
   long entryType = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   if(entryType != DEAL_ENTRY_OUT && entryType != DEAL_ENTRY_OUT_BY) return;
   g_journal.Write("EXIT", HistoryDealGetString(trans.deal, DEAL_SYMBOL),
                   StringFormat("price=%.5f profit=%.2f commission=%.2f swap=%.2f reason=%d",
                                HistoryDealGetDouble(trans.deal, DEAL_PRICE), HistoryDealGetDouble(trans.deal, DEAL_PROFIT),
                                HistoryDealGetDouble(trans.deal, DEAL_COMMISSION), HistoryDealGetDouble(trans.deal, DEAL_SWAP),
                                (int)HistoryDealGetInteger(trans.deal, DEAL_REASON)));
  }

//+------------------------------------------------------------------+
//| Custom tester criterion: Profit Factor penalised by drawdown and  |
//| by low trade count (discourages overfitting to a handful of wins) |
//+------------------------------------------------------------------+
double OnTester()
  {
   double pf     = TesterStatistics(STAT_PROFIT_FACTOR);
   double trades = TesterStatistics(STAT_TRADES);
   double ddPct  = TesterStatistics(STAT_EQUITY_DDREL_PERCENT);
   if(trades < 30) return(0);
   return(pf * MathSqrt(trades) / (1.0 + ddPct));
  }
