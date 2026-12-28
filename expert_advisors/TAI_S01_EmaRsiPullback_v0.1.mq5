//+------------------------------------------------------------------+
//| TAI_S01_EmaRsiPullback_v0.1.mq5                                   |
//| TRADING_AI_PROJECT — candidate strategy S01 (H1, XAUUSD focus)     |
//|                                                                   |
//| Same rules as backtests/python/strategies.py s01_ema_rsi_pullback |
//|  Long : EMA50 > EMA200, close > EMA200, RSI(14) crosses up 40     |
//|  Short: EMA50 < EMA200, close < EMA200, RSI(14) crosses down 60   |
//|  Signal on CLOSED H1 bar, market entry on the next tick.          |
//|  SL = 1.5 x ATR(14) from entry, TP = 2R. One position at a time.  |
//| Demo / Strategy Tester only (TAI_Risk.mqh guard).                 |
//+------------------------------------------------------------------+
#property copyright "TRADING_AI_PROJECT"
#property version   "1.00"
#property description "S01 EMA/RSI pullback v0.1 — demo/tester only"

#include <TAI\TAI_Risk.mqh>

input group "S01 strategy"
input double InpAtrMult         = 1.5;   // SL distance, x ATR(14) H1
input double InpRR              = 2.0;   // TP in R
input double InpRsiLow          = 40;    // long trigger (cross up)
input double InpRsiHigh         = 60;    // short trigger (cross down)

input group "Risk (hard limits in TAI_Risk.mqh)"
input double InpRiskPct         = 0.25;
input double InpMaxDailyLossPct = 1.5;
input double InpMaxWeeklyLossPct= 3.0;
input int    InpMaxPositions    = 3;
input bool   InpCloseOnLimit    = true;
input int    InpMaxSpreadPts    = 80;    // XAUUSD 2 digits: 80 pts = 0.80 USD
input double InpBreakEvenR      = 0.0;   // 0 = off (matches Python test)
input double InpTrailStartR     = 0.0;   // 0 = off
input double InpTrailATR        = 2.0;
input bool   InpNewsFilter      = true;  // live/demo only
input int    InpNewsMinsBefore  = 30;
input int    InpNewsMinsAfter   = 30;
input bool   InpNewsFailSafe    = true;
input bool   InpEmergencyStop   = false;
input long   InpMagic           = 2026001;

CTrade      g_trade;
CTaiRisk    g_risk;
CTaiJournal g_journal;
int g_ema50 = INVALID_HANDLE, g_ema200 = INVALID_HANDLE, g_rsi = INVALID_HANDLE, g_atr = INVALID_HANDLE;
datetime g_lastBar = 0;

bool Buf(const int h, const int shift, double &v)
  {
   double b[];
   if(CopyBuffer(h, 0, shift, 1, b) != 1) return(false);
   v = b[0];
   return(true);
  }

bool HasOwnPosition()
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t != 0 && PositionGetInteger(POSITION_MAGIC) == InpMagic && PositionGetString(POSITION_SYMBOL) == _Symbol)
         return(true);
     }
   return(false);
  }

void LogSymbolSpec()
  {
   string s = StringFormat("digits=%d point=%s contract=%s tick_size=%s tick_value=%s vol_min=%s vol_step=%s vol_max=%s stops_level=%d freeze=%d spread=%d swap_long=%s swap_short=%s trade_mode=%d calc_mode=%d margin_ccy=%s profit_ccy=%s bid=%s ask=%s",
      (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS), DoubleToString(_Point, 8),
      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE), 2),
      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE), 8),
      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE), 6),
      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), 2),
      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), 2),
      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX), 2),
      (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL), (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL),
      (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD),
      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG), 2), DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_SWAP_SHORT), 2),
      (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_MODE), (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_CALC_MODE),
      SymbolInfoString(_Symbol, SYMBOL_CURRENCY_MARGIN), SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT),
      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_BID), (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS)),
      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_ASK), (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS)));
   string acc = StringFormat("account_mode=%s server=%s currency=%s leverage=%d balance=%.2f equity=%.2f connected=%d algo_allowed=%d tester=%d server_time=%s gmt=%s",
      ((ENUM_ACCOUNT_TRADE_MODE)AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO) ? "DEMO" :
      (((ENUM_ACCOUNT_TRADE_MODE)AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_REAL) ? "REAL" : "CONTEST"),
      AccountInfoString(ACCOUNT_SERVER), AccountInfoString(ACCOUNT_CURRENCY), (int)AccountInfoInteger(ACCOUNT_LEVERAGE),
      AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY),
      (int)TerminalInfoInteger(TERMINAL_CONNECTED), (int)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED),
      (int)MQLInfoInteger(MQL_TESTER), TimeToString(TimeTradeServer(), TIME_DATE | TIME_SECONDS), TimeToString(TimeGMT(), TIME_DATE | TIME_SECONDS));
   Print("TAI SPEC ", _Symbol, " ", s);
   Print("TAI ACCOUNT ", acc);
   g_journal.Write("SPEC", _Symbol, s);
   g_journal.Write("ACCOUNT", _Symbol, acc);
  }

int OnInit()
  {
   if(!TaiIsDemoOrTester())
     {
      Alert("TAI EA: REAL account detected. This EA runs only on DEMO or in the Strategy Tester. Stopped.");
      return(INIT_FAILED);
     }
   if(InpAtrMult <= 0 || InpRR <= 0 || InpRsiLow <= 0 || InpRsiHigh >= 100)
      return(INIT_PARAMETERS_INCORRECT);
   g_journal.Init(StringFormat("TAI_journal_%I64d.csv", InpMagic));
   g_trade.SetExpertMagicNumber(InpMagic);
   g_trade.SetDeviationInPoints(30);
   g_trade.SetTypeFillingBySymbol(_Symbol);
   if(!g_risk.Init(InpMagic, InpRiskPct, InpMaxDailyLossPct, InpMaxWeeklyLossPct, InpMaxPositions,
                   InpCloseOnLimit, GetPointer(g_journal), GetPointer(g_trade)))
      return(INIT_PARAMETERS_INCORRECT);
   g_ema50  = iMA(_Symbol, PERIOD_H1, 50, 0, MODE_EMA, PRICE_CLOSE);
   g_ema200 = iMA(_Symbol, PERIOD_H1, 200, 0, MODE_EMA, PRICE_CLOSE);
   g_rsi    = iRSI(_Symbol, PERIOD_H1, 14, PRICE_CLOSE);
   g_atr    = iATR(_Symbol, PERIOD_H1, 14);
   if(g_ema50 == INVALID_HANDLE || g_ema200 == INVALID_HANDLE || g_rsi == INVALID_HANDLE || g_atr == INVALID_HANDLE)
      return(INIT_FAILED);
   if(InpEmergencyStop)
      GlobalVariableSet(TAI_EMERGENCY_GV, 1);
   g_journal.Write("INIT", _Symbol, StringFormat("S01 v0.1 risk=%.2f%%", InpRiskPct));
   LogSymbolSpec();
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   if(g_ema50 != INVALID_HANDLE)  IndicatorRelease(g_ema50);
   if(g_ema200 != INVALID_HANDLE) IndicatorRelease(g_ema200);
   if(g_rsi != INVALID_HANDLE)    IndicatorRelease(g_rsi);
   if(g_atr != INVALID_HANDLE)    IndicatorRelease(g_atr);
   g_journal.Write("DEINIT", _Symbol, StringFormat("reason=%d", reason));
  }

void OnTick()
  {
   if(!g_risk.Update(_Symbol)) return;
   TaiManagePositions(g_trade, InpMagic, _Symbol, InpBreakEvenR, InpTrailStartR, InpTrailATR, g_atr);

   datetime bar = iTime(_Symbol, PERIOD_H1, 0);
   if(bar == 0 || bar == g_lastBar) return;
   g_lastBar = bar;
   if(!MQLInfoInteger(MQL_TESTER))
      g_journal.Write("HEARTBEAT", _Symbol, StringFormat("bid=%s ask=%s day_loss=%.2f%% week_loss=%.2f%%",
                      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_BID), _Digits),
                      DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_ASK), _Digits), g_risk.DayLossPct(), g_risk.WeekLossPct()));
   if(HasOwnPosition()) return;                       // one position at a time
   if(!g_risk.EnvironmentOk(_Symbol)) return;

   double e50, e200, r1, r2, atr;
   if(!Buf(g_ema50, 1, e50) || !Buf(g_ema200, 1, e200) || !Buf(g_rsi, 1, r1) || !Buf(g_rsi, 2, r2) || !Buf(g_atr, 1, atr)) return;
   double c1 = iClose(_Symbol, PERIOD_H1, 1);
   if(c1 <= 0 || atr <= 0) return;

   ENUM_ORDER_TYPE type = ORDER_TYPE_BUY;
   if(e50 > e200 && c1 > e200 && r2 < InpRsiLow && r1 >= InpRsiLow)          type = ORDER_TYPE_BUY;
   else if(e50 < e200 && c1 < e200 && r2 > InpRsiHigh && r1 <= InpRsiHigh)   type = ORDER_TYPE_SELL;
   else return;

   string side = (type == ORDER_TYPE_BUY) ? "BUY" : "SELL";
   g_journal.Write("SIGNAL", _Symbol, StringFormat("%s close=%s rsi=%.1f->%.1f ema50=%s ema200=%s atr=%s", side,
                   DoubleToString(c1, _Digits), r2, r1, DoubleToString(e50, _Digits), DoubleToString(e200, _Digits), DoubleToString(atr, _Digits)));
   if(!g_risk.CanOpenNew())                         { g_journal.Write("SKIP_MAX_POSITIONS", _Symbol, side); return; }
   if(!g_risk.SpreadOk(_Symbol, InpMaxSpreadPts))   { g_journal.Write("SKIP_SPREAD", _Symbol, side); return; }
   if(InpNewsFilter && g_risk.NewsBlocked(_Symbol, InpNewsMinsBefore, InpNewsMinsAfter, InpNewsFailSafe))
     { g_journal.Write("SKIP_NEWS", _Symbol, side); return; }

   double entry = (type == ORDER_TYPE_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double dist  = InpAtrMult * atr;
   double sl = NormalizeDouble((type == ORDER_TYPE_BUY) ? entry - dist : entry + dist, _Digits);
   double tp = NormalizeDouble((type == ORDER_TYPE_BUY) ? entry + InpRR * dist : entry - InpRR * dist, _Digits);
   double stops = (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point;
   if(dist <= stops) { g_journal.Write("SKIP_STOPS_LEVEL", _Symbol, side); return; }

   string why;
   double lots = g_risk.CalcLots(_Symbol, type, entry, sl, why);
   if(lots <= 0) { g_journal.Write("SKIP_LOT", _Symbol, side + " " + why); return; }

   bool ok = false;
   for(int attempt = 0; attempt < 3 && !ok; attempt++)
     {
      if(attempt > 0)
        {
         Sleep(500);
         entry = (type == ORDER_TYPE_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
         sl = NormalizeDouble((type == ORDER_TYPE_BUY) ? entry - dist : entry + dist, _Digits);
         tp = NormalizeDouble((type == ORDER_TYPE_BUY) ? entry + InpRR * dist : entry - InpRR * dist, _Digits);
        }
      ok = (type == ORDER_TYPE_BUY) ? g_trade.Buy(lots, _Symbol, 0, sl, tp, "TAI S01 v0.1")
                                    : g_trade.Sell(lots, _Symbol, 0, sl, tp, "TAI S01 v0.1");
      uint rc = g_trade.ResultRetcode();
      if(!ok && rc != TRADE_RETCODE_REQUOTE && rc != TRADE_RETCODE_PRICE_CHANGED && rc != TRADE_RETCODE_PRICE_OFF)
         break;
     }
   g_journal.Write(ok ? "ENTRY" : "ENTRY_FAILED", _Symbol,
                   StringFormat("%s lots=%.2f signal_close=%s fill=%s sl=%s tp=%s retcode=%u %s", side, lots,
                                DoubleToString(c1, _Digits), DoubleToString(g_trade.ResultPrice(), _Digits),
                                DoubleToString(sl, _Digits), DoubleToString(tp, _Digits), g_trade.ResultRetcode(), why));
  }

void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(!HistoryDealSelect(trans.deal)) return;
   if(HistoryDealGetInteger(trans.deal, DEAL_MAGIC) != InpMagic) return;
   long entryType = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
   if(entryType != DEAL_ENTRY_OUT && entryType != DEAL_ENTRY_OUT_BY) return;
   g_journal.Write("EXIT", HistoryDealGetString(trans.deal, DEAL_SYMBOL),
                   StringFormat("price=%s profit=%.2f commission=%.2f swap=%.2f reason=%d",
                                DoubleToString(HistoryDealGetDouble(trans.deal, DEAL_PRICE), _Digits),
                                HistoryDealGetDouble(trans.deal, DEAL_PROFIT), HistoryDealGetDouble(trans.deal, DEAL_COMMISSION),
                                HistoryDealGetDouble(trans.deal, DEAL_SWAP), (int)HistoryDealGetInteger(trans.deal, DEAL_REASON)));
  }

double OnTester()
  {
   double pf = TesterStatistics(STAT_PROFIT_FACTOR), n = TesterStatistics(STAT_TRADES), dd = TesterStatistics(STAT_EQUITY_DDREL_PERCENT);
   if(n < 30) return(0);
   return(pf * MathSqrt(n) / (1.0 + dd));
  }
