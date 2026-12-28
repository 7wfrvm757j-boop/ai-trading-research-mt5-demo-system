//+------------------------------------------------------------------+
//| TAI_Risk.mqh — TRADING_AI_PROJECT shared risk & safety module     |
//| Version 0.1 (2026-12-27)                                          |
//|                                                                   |
//| Safety rules enforced in code (see risk_management/RISK_POLICY.md)|
//|  * DEMO-ONLY guard: refuses to run on a real/contest account      |
//|    outside the Strategy Tester. No input can override this.       |
//|  * Risk per trade is capped at 0.5% of balance.                   |
//|  * Lot is FLOORED to volume step; if below min lot -> no trade    |
//|    (never rounded up, because that would exceed the risk limit).  |
//|  * Daily (1.5%) and weekly (3%) equity loss limits halt trading.  |
//|  * Max open positions across all TAI EAs (magic block).           |
//|  * No martingale / grid / averaging: one position per signal,     |
//|    lot depends only on balance and stop distance.                 |
//|  * Emergency stop: input OR global variable TAI_EMERGENCY_STOP=1  |
//|    (set it from MT5 Tools > Global Variables, F3).                |
//+------------------------------------------------------------------+
#ifndef TAI_RISK_MQH
#define TAI_RISK_MQH

#include <Trade\Trade.mqh>

#define TAI_HARD_MAX_RISK_PCT 0.5
#define TAI_EMERGENCY_GV      "TAI_EMERGENCY_STOP"

//--- true only in Strategy Tester or on a DEMO account
bool TaiIsDemoOrTester()
  {
   if(MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_OPTIMIZATION))
      return(true);
   return((ENUM_ACCOUNT_TRADE_MODE)AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO);
  }

//+------------------------------------------------------------------+
//| Journal: CSV in Common\Files (shared by terminal and tester)      |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| Key event names blocked even when the calendar marks them MED     |
//+------------------------------------------------------------------+
bool TaiIsKeyEvent(const string name)
  {
   string keys[] = {"FOMC", "Fed ", "Federal Funds", "Interest Rate", "Nonfarm", "Non-Farm", "CPI", "PCE", "GDP", "Powell", "ECB Press", "BoJ"};
   for(int i = 0; i < ArraySize(keys); i++)
      if(StringFind(name, keys[i]) >= 0) return(true);
   return(false);
  }

class CTaiJournal
  {
private:
   string            m_file;
public:
   void              Init(const string name) { m_file = MQLInfoInteger(MQL_TESTER) ? "TESTER_" + name : name; } // tester runs never mix with demo/live journal
   void              Write(const string event, const string symbol, const string details)
     {
      if(MQLInfoInteger(MQL_OPTIMIZATION)) return;   // many agents in parallel: no shared journal
      int h = FileOpen(m_file, FILE_READ | FILE_WRITE | FILE_CSV | FILE_COMMON | FILE_SHARE_READ | FILE_ANSI, ';');
      if(h == INVALID_HANDLE)
        {
         PrintFormat("TAI journal: cannot open %s, error %d", m_file, GetLastError());
         return;
        }
      if(FileSize(h) == 0)
         FileWrite(h, "server_time", "event", "symbol", "spread_pts", "equity", "details");
      FileSeek(h, 0, SEEK_END);
      long spread = SymbolInfoInteger(symbol, SYMBOL_SPREAD);
      FileWrite(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS), event, symbol,
                IntegerToString(spread), DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2), details);
      FileClose(h);
     }
  };

//+------------------------------------------------------------------+
//| Risk manager                                                      |
//+------------------------------------------------------------------+
class CTaiRisk
  {
private:
   long              m_magic;
   long              m_magicBase;
   double            m_riskPct;
   double            m_maxDailyLossPct;
   double            m_maxWeeklyLossPct;
   int               m_maxPositions;
   bool              m_closeOnLimit;
   datetime          m_dayStart;
   datetime          m_weekStart;
   double            m_dayStartEquity;
   double            m_weekStartEquity;
   bool              m_haltDaily;
   bool              m_haltWeekly;
   bool              m_wasConnected;
   datetime          m_disconnectedAt;
   CTaiJournal      *m_journal;
   CTrade           *m_trade;

   string            Gv(const string k) { return("TAI_" + IntegerToString(m_magic) + "_" + k); }
   double            Load(const string k, const double def) { return(GlobalVariableCheck(Gv(k)) ? GlobalVariableGet(Gv(k)) : def); }
   void              Save(const string k, const double v) { GlobalVariableSet(Gv(k), v); if(!MQLInfoInteger(MQL_TESTER)) GlobalVariablesFlush(); }

   datetime          DayStartOf(const datetime t) { return(t - (t % 86400)); }
   datetime          WeekStartOf(const datetime t)
     {
      MqlDateTime s;
      TimeToStruct(t, s);
      int back = (s.day_of_week + 6) % 7;           // Monday = 0
      return(DayStartOf(t) - back * 86400);
     }

public:
                     CTaiRisk() : m_journal(NULL), m_trade(NULL), m_haltDaily(false), m_haltWeekly(false),
                     m_wasConnected(true), m_disconnectedAt(0) {}

   bool              Init(const long magic, const double riskPct, const double maxDailyPct, const double maxWeeklyPct,
                          const int maxPositions, const bool closeOnLimit, CTaiJournal *journal, CTrade *trade)
     {
      m_magic          = magic;
      m_magicBase      = magic - (magic % 1000);
      m_riskPct        = MathMin(riskPct, TAI_HARD_MAX_RISK_PCT);
      m_maxDailyLossPct  = maxDailyPct;
      m_maxWeeklyLossPct = maxWeeklyPct;
      m_maxPositions   = maxPositions;
      m_closeOnLimit   = closeOnLimit;
      m_journal        = journal;
      m_trade          = trade;
      if(riskPct > TAI_HARD_MAX_RISK_PCT)
         PrintFormat("TAI: risk %.2f%% capped to hard maximum %.2f%%", riskPct, TAI_HARD_MAX_RISK_PCT);
      if(riskPct <= 0 || maxDailyPct <= 0 || maxWeeklyPct <= 0 || maxPositions <= 0)
         return(false);
      //--- restore today's / this week's starting equity after a restart
      datetime now = TimeCurrent();
      m_dayStart  = DayStartOf(now);
      m_weekStart = WeekStartOf(now);
      double eq = AccountInfoDouble(ACCOUNT_EQUITY);
      m_dayStartEquity  = ((datetime)Load("day", 0) == m_dayStart)  ? Load("dayEq", eq)  : eq;
      m_weekStartEquity = ((datetime)Load("week", 0) == m_weekStart) ? Load("weekEq", eq) : eq;
      Save("day", (double)m_dayStart);
      Save("dayEq", m_dayStartEquity);
      Save("week", (double)m_weekStart);
      Save("weekEq", m_weekStartEquity);
      return(true);
     }

   //--- call every tick. Returns false if trading must not continue.
   bool              Update(const string symbol)
     {
      datetime now = TimeCurrent();
      double eq = AccountInfoDouble(ACCOUNT_EQUITY);
      if(DayStartOf(now) != m_dayStart)
        {
         m_dayStart = DayStartOf(now);
         m_dayStartEquity = eq;
         m_haltDaily = false;
         Save("day", (double)m_dayStart);
         Save("dayEq", eq);
        }
      if(WeekStartOf(now) != m_weekStart)
        {
         m_weekStart = WeekStartOf(now);
         m_weekStartEquity = eq;
         m_haltWeekly = false;
         Save("week", (double)m_weekStart);
         Save("weekEq", eq);
        }
      double dayLoss  = (m_dayStartEquity  > 0) ? (m_dayStartEquity  - eq) / m_dayStartEquity  * 100.0 : 0;
      double weekLoss = (m_weekStartEquity > 0) ? (m_weekStartEquity - eq) / m_weekStartEquity * 100.0 : 0;
      if(!m_haltDaily && dayLoss >= m_maxDailyLossPct)
        {
         m_haltDaily = true;
         m_journal.Write("HALT_DAILY_LOSS", symbol, StringFormat("day_loss=%.2f%% limit=%.2f%%", dayLoss, m_maxDailyLossPct));
         if(m_closeOnLimit) CloseAll(symbol, "daily loss limit");
        }
      if(!m_haltWeekly && weekLoss >= m_maxWeeklyLossPct)
        {
         m_haltWeekly = true;
         m_journal.Write("HALT_WEEKLY_LOSS", symbol, StringFormat("week_loss=%.2f%% limit=%.2f%%", weekLoss, m_maxWeeklyLossPct));
         if(m_closeOnLimit) CloseAll(symbol, "weekly loss limit");
        }
      if(EmergencyActive())
        {
         CloseAll(symbol, "EMERGENCY STOP");
         return(false);
        }
      return(!m_haltDaily && !m_haltWeekly);
     }

   bool              EmergencyActive()
     {
      return(GlobalVariableCheck(TAI_EMERGENCY_GV) && GlobalVariableGet(TAI_EMERGENCY_GV) > 0.5);
     }

   //--- terminal / account / connection checks (connection monitoring)
   bool              EnvironmentOk(const string symbol)
     {
      if(MQLInfoInteger(MQL_TESTER))
         return(true);
      bool connected = (bool)TerminalInfoInteger(TERMINAL_CONNECTED);
      if(!connected && m_wasConnected)
        {
         m_disconnectedAt = TimeLocal();
         m_journal.Write("CONNECTION_LOST", symbol, "");
        }
      if(connected && !m_wasConnected)
         m_journal.Write("CONNECTION_RESTORED", symbol,
                         StringFormat("offline_seconds=%d", (int)(TimeLocal() - m_disconnectedAt)));
      m_wasConnected = connected;
      if(!connected) return(false);
      if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)) return(false);
      if(!MQLInfoInteger(MQL_TRADE_ALLOWED)) return(false);
      if(!AccountInfoInteger(ACCOUNT_TRADE_EXPERT)) return(false);
      if(!TaiIsDemoOrTester()) return(false);              // belt and braces
      return(true);
     }

   int               CountOpenPositions()
     {
      int n = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         if(PositionGetSymbol(i) == "") continue;
         long mg = PositionGetInteger(POSITION_MAGIC);
         if(mg - (mg % 1000) == m_magicBase) n++;
        }
      return(n);
     }

   bool              CanOpenNew() { return(CountOpenPositions() < m_maxPositions); }

   //--- risk-based lot size. Returns 0 when the trade cannot respect the risk limit.
   double            CalcLots(const string symbol, const ENUM_ORDER_TYPE type, const double entry, const double sl, string &why)
     {
      double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
      if(entry <= 0 || sl <= 0 || MathAbs(entry - sl) < 5 * point) { why = "invalid stop distance"; return(0); }
      if(type == ORDER_TYPE_BUY && sl >= entry)  { why = "buy SL above entry"; return(0); }
      if(type == ORDER_TYPE_SELL && sl <= entry) { why = "sell SL below entry"; return(0); }

      //--- money lost on 1.0 lot if SL is hit (handles tick value, contract size, cross currency)
      double pnl = 0;
      if(!OrderCalcProfit(type, symbol, 1.0, entry, sl, pnl)) { why = StringFormat("OrderCalcProfit error %d", GetLastError()); return(0); }
      double lossPerLot = MathAbs(pnl);
      //--- independent cross-check with tick size / tick value
      double tickSize  = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
      double tickValue = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
      double lossPerLot2 = (tickSize > 0) ? MathAbs(entry - sl) / tickSize * tickValue : 0;
      if(lossPerLot <= 0) lossPerLot = lossPerLot2;
      if(lossPerLot <= 0) { why = "zero loss per lot"; return(0); }

      double riskMoney = AccountInfoDouble(ACCOUNT_BALANCE) * m_riskPct / 100.0;
      double lots = riskMoney / lossPerLot;
      double step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
      double vmin = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
      double vmax = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
      if(step <= 0) { why = "zero volume step"; return(0); }
      lots = MathFloor(lots / step + 1e-9) * step;
      if(lots < vmin)
        {
         why = StringFormat("lot %.4f below min %.2f at %.2f%% risk", lots, vmin, m_riskPct);
         return(0);
        }
      if(lots > vmax) lots = vmax;
      //--- margin check: never use more than 50% of free margin on one trade
      double margin = 0;
      if(OrderCalcMargin(type, symbol, lots, entry, margin) && margin > 0.5 * AccountInfoDouble(ACCOUNT_MARGIN_FREE))
        {
         why = StringFormat("margin %.2f too high", margin);
         return(0);
        }
      int digits = (int)MathMax(0, MathCeil(-MathLog10(step) - 1e-9));
      why = StringFormat("risk=%.2f loss/lot=%.2f(check %.2f) lots=%.2f", riskMoney, lossPerLot, lossPerLot2, lots);
      return(NormalizeDouble(lots, digits));
     }

   //--- spread filter (points)
   bool              SpreadOk(const string symbol, const int maxSpreadPts)
     {
      double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
      double spread = (SymbolInfoDouble(symbol, SYMBOL_ASK) - SymbolInfoDouble(symbol, SYMBOL_BID)) / point;
      return(spread <= maxSpreadPts);
     }

   //--- high-impact news filter (MQL5 economic calendar). Not available in tester.
   bool              NewsBlocked(const string symbol, const int minsBefore, const int minsAfter, const bool failSafe)
     {
      if(MQLInfoInteger(MQL_TESTER)) return(false);
      string c1 = SymbolInfoString(symbol, SYMBOL_CURRENCY_BASE);
      string c2 = SymbolInfoString(symbol, SYMBOL_CURRENCY_PROFIT);
      datetime now = TimeTradeServer();
      MqlCalendarValue values[];
      ResetLastError();
      int n = CalendarValueHistory(values, now - minsAfter * 60, now + minsBefore * 60);
      if(n < 0 || (n == 0 && GetLastError() != 0))
         return(failSafe);                       // calendar unavailable -> block if fail-safe
      for(int i = 0; i < n; i++)
        {
         MqlCalendarEvent ev;
         if(!CalendarEventById(values[i].event_id, ev)) continue;
         // MT5 calendar rates some market-moving events (e.g. "FOMC Minutes") only MODERATE: block those by name too
         if(ev.importance != CALENDAR_IMPORTANCE_HIGH && !(ev.importance == CALENDAR_IMPORTANCE_MODERATE && TaiIsKeyEvent(ev.name))) continue;
         MqlCalendarCountry ctry;
         if(!CalendarCountryById(ev.country_id, ctry)) continue;
         if(ctry.currency == c1 || ctry.currency == c2)
            return(true);
        }
      return(false);
     }

   //--- close every position of this EA's magic block
   void              CloseAll(const string symbol, const string reason)
     {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         long mg = PositionGetInteger(POSITION_MAGIC);
         if(mg - (mg % 1000) != m_magicBase) continue;
         if(!m_trade.PositionClose(ticket))
            PrintFormat("TAI: close %I64u failed, retcode %u", ticket, m_trade.ResultRetcode());
         else
            m_journal.Write("CLOSE_ALL", PositionGetString(POSITION_SYMBOL), reason);
        }
     }

   double            DayLossPct()  { double eq = AccountInfoDouble(ACCOUNT_EQUITY); return(m_dayStartEquity  > 0 ? (m_dayStartEquity  - eq) / m_dayStartEquity  * 100 : 0); }
   double            WeekLossPct() { double eq = AccountInfoDouble(ACCOUNT_EQUITY); return(m_weekStartEquity > 0 ? (m_weekStartEquity - eq) / m_weekStartEquity * 100 : 0); }
   bool              Halted() { return(m_haltDaily || m_haltWeekly); }
  };

//+------------------------------------------------------------------+
//| Break-even and ATR trailing for positions of one magic number     |
//| Initial risk R is taken from the opening order's SL in history.   |
//+------------------------------------------------------------------+
void TaiManagePositions(CTrade &trade, const long magic, const string symbol, const double beAtR,
                        const double trailStartR, const double trailAtr, const int atrHandle)
  {
   double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
   double stopsLevel = (double)SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL) * point;
   int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(PositionGetInteger(POSITION_MAGIC) != magic || PositionGetString(POSITION_SYMBOL) != symbol) continue;
      long   type  = PositionGetInteger(POSITION_TYPE);
      double open  = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl    = PositionGetDouble(POSITION_SL);
      double tp    = PositionGetDouble(POSITION_TP);
      long   posId = PositionGetInteger(POSITION_IDENTIFIER);
      if(!HistoryOrderSelect((ulong)posId)) continue;
      double initSl = HistoryOrderGetDouble((ulong)posId, ORDER_SL);
      if(initSl <= 0) initSl = sl;
      double R = MathAbs(open - initSl);
      if(R <= 0) continue;
      double price = (type == POSITION_TYPE_BUY) ? SymbolInfoDouble(symbol, SYMBOL_BID) : SymbolInfoDouble(symbol, SYMBOL_ASK);
      double profitR = (type == POSITION_TYPE_BUY) ? (price - open) / R : (open - price) / R;
      double newSl = sl;
      //--- break-even (+1 point) once price reaches beAtR
      if(beAtR > 0 && profitR >= beAtR)
        {
         double be = (type == POSITION_TYPE_BUY) ? open + point : open - point;
         if(type == POSITION_TYPE_BUY && (newSl < be)) newSl = be;
         if(type == POSITION_TYPE_SELL && (newSl > be || newSl == 0)) newSl = be;
        }
      //--- ATR trailing once price reaches trailStartR
      if(trailStartR > 0 && trailAtr > 0 && profitR >= trailStartR)
        {
         double atr[];
         if(atrHandle != INVALID_HANDLE && CopyBuffer(atrHandle, 0, 1, 1, atr) == 1)
           {
            double t = (type == POSITION_TYPE_BUY) ? price - trailAtr * atr[0] : price + trailAtr * atr[0];
            if(type == POSITION_TYPE_BUY && t > newSl) newSl = t;
            if(type == POSITION_TYPE_SELL && t < newSl) newSl = t;
           }
        }
      newSl = NormalizeDouble(newSl, digits);
      if(newSl == sl) continue;
      if(MathAbs(price - newSl) <= stopsLevel) continue;
      if(!trade.PositionModify(ticket, newSl, tp))
         PrintFormat("TAI: modify %I64u failed, retcode %u", ticket, trade.ResultRetcode());
     }
  }

#endif // TAI_RISK_MQH
