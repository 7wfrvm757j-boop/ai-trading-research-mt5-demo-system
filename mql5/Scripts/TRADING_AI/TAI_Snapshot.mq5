//+------------------------------------------------------------------+
//| TAI_Snapshot.mq5 — READ-ONLY market/account snapshot.             |
//| Sends no orders. Writes Common\Files\TAI_snapshot.txt             |
//| Waits for connection, account data, history sync and calendar.    |
//+------------------------------------------------------------------+
#property copyright "TRADING_AI_PROJECT"
#property version   "1.10"
#property script_show_inputs false

input string InpSymbols = "EURUSD,USDJPY,XAUUSD";

int g_h = INVALID_HANDLE;
void Out(const string s) { Print(s); if(g_h != INVALID_HANDLE) FileWriteString(g_h, s + "\r\n"); }

double Ind(const int handle, const int shift)
  {
   double b[]; if(handle == INVALID_HANDLE) return(EMPTY_VALUE);
   for(int i = 0; i < 100; i++) { if(CopyBuffer(handle, 0, shift, 1, b) == 1) return(b[0]); Sleep(100); }
   return(EMPTY_VALUE);
  }

void SyncSeries(const string s)
  {
   ENUM_TIMEFRAMES tfs[] = {PERIOD_M15, PERIOD_H1, PERIOD_H4, PERIOD_D1, PERIOD_W1};
   for(int q = 0; q < 5; q++)
      for(int w = 0; w < 150 && !SeriesInfoInteger(s, tfs[q], SERIES_SYNCHRONIZED); w++)
        {
         MqlRates tmp[];
         CopyRates(s, tfs[q], 0, 10, tmp);
         Sleep(200);
        }
  }

void OnStart()
  {
   for(int w = 0; w < 120 && (!TerminalInfoInteger(TERMINAL_CONNECTED) || AccountInfoDouble(ACCOUNT_BALANCE) <= 0); w++)
      Sleep(500);
   g_h = FileOpen("TAI_snapshot.txt", FILE_WRITE | FILE_TXT | FILE_COMMON | FILE_ANSI);
   ENUM_ACCOUNT_TRADE_MODE mode = (ENUM_ACCOUNT_TRADE_MODE)AccountInfoInteger(ACCOUNT_TRADE_MODE);
   Out(StringFormat("SNAPSHOT server_time=%s gmt=%s", TimeToString(TimeTradeServer(), TIME_DATE | TIME_SECONDS),
                    TimeToString(TimeGMT(), TIME_DATE | TIME_SECONDS)));
   Out(StringFormat("ACCOUNT mode=%s server=%s company=%s currency=%s leverage=1:%d balance=%.2f equity=%.2f margin_free=%.2f positions=%d orders=%d connected=%d terminal_algo=%d margin_mode=%d",
                    mode == ACCOUNT_TRADE_MODE_DEMO ? "DEMO" : (mode == ACCOUNT_TRADE_MODE_REAL ? "REAL" : "CONTEST"),
                    AccountInfoString(ACCOUNT_SERVER), AccountInfoString(ACCOUNT_COMPANY), AccountInfoString(ACCOUNT_CURRENCY),
                    (int)AccountInfoInteger(ACCOUNT_LEVERAGE), AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY),
                    AccountInfoDouble(ACCOUNT_MARGIN_FREE), PositionsTotal(), OrdersTotal(),
                    (int)TerminalInfoInteger(TERMINAL_CONNECTED), (int)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED),
                    (int)AccountInfoInteger(ACCOUNT_MARGIN_MODE)));
   string syms[]; int n = StringSplit(InpSymbols, ',', syms);
   for(int k = 0; k < n; k++)
     {
      string s = syms[k];
      bool sel = SymbolSelect(s, true);
      SyncSeries(s);
      MqlTick t; bool hasTick = SymbolInfoTick(s, t);
      int dg = (int)SymbolInfoInteger(s, SYMBOL_DIGITS);
      Out(StringFormat("QUOTE %s selected=%d tick=%d bid=%s ask=%s spread_pts=%d last_tick=%s age_sec=%d trade_mode=%d",
                       s, (int)sel, (int)hasTick, DoubleToString(t.bid, dg), DoubleToString(t.ask, dg),
                       (int)SymbolInfoInteger(s, SYMBOL_SPREAD), TimeToString(t.time, TIME_DATE | TIME_SECONDS),
                       (int)(TimeCurrent() - t.time), (int)SymbolInfoInteger(s, SYMBOL_TRADE_MODE)));
      Out(StringFormat("SYNC %s M15=%d H1=%d H4=%d D1=%d", s, (int)SeriesInfoInteger(s, PERIOD_M15, SERIES_SYNCHRONIZED),
                       (int)SeriesInfoInteger(s, PERIOD_H1, SERIES_SYNCHRONIZED), (int)SeriesInfoInteger(s, PERIOD_H4, SERIES_SYNCHRONIZED),
                       (int)SeriesInfoInteger(s, PERIOD_D1, SERIES_SYNCHRONIZED)));
      MqlRates r[]; ArraySetAsSeries(r, true);
      int got = 0;
      for(int i = 0; i < 100 && got <= 0; i++) { got = CopyRates(s, PERIOD_M15, 0, 500, r); if(got <= 0) Sleep(100); }
      Out(StringFormat("M15 %s copied=%d total_bars_in_terminal=%d oldest_copied=%s", s, got, Bars(s, PERIOD_M15),
                       got > 0 ? TimeToString(r[got - 1].time) : "-"));
      for(int i = 4; i >= 0 && got > 4; i--)
         Out(StringFormat("M15 %s %s O=%s H=%s L=%s C=%s ticks=%I64d spread=%d", s, TimeToString(r[i].time),
                          DoubleToString(r[i].open, dg), DoubleToString(r[i].high, dg), DoubleToString(r[i].low, dg),
                          DoubleToString(r[i].close, dg), r[i].tick_volume, r[i].spread));
      ENUM_TIMEFRAMES tfs[] = {PERIOD_D1, PERIOD_H4, PERIOD_H1, PERIOD_M15};
      for(int j = 0; j < 4; j++)
        {
         ENUM_TIMEFRAMES tf = tfs[j];
         int hA = iATR(s, tf, 14), h50 = iMA(s, tf, 50, 0, MODE_EMA, PRICE_CLOSE), h200 = iMA(s, tf, 200, 0, MODE_EMA, PRICE_CLOSE), hR = iRSI(s, tf, 14, PRICE_CLOSE);
         double atr = Ind(hA, 1), e50 = Ind(h50, 1), e200 = Ind(h200, 1), rsi = Ind(hR, 1), c = iClose(s, tf, 1);
         Out(StringFormat("TF %s %s bar1=%s close1=%s ATR14=%s EMA50=%s EMA200=%s RSI14=%.1f trend=%s", s, EnumToString(tf),
                          TimeToString(iTime(s, tf, 1)), DoubleToString(c, dg), DoubleToString(atr, dg), DoubleToString(e50, dg),
                          DoubleToString(e200, dg), rsi,
                          (e50 > e200 && c > e200) ? "UP" : ((e50 < e200 && c < e200) ? "DOWN" : "MIXED")));
         IndicatorRelease(hA); IndicatorRelease(h50); IndicatorRelease(h200); IndicatorRelease(hR);
        }
      for(int b = 3; b >= 0; b--)
         Out(StringFormat("D1 %s %s O=%s H=%s L=%s C=%s", s, TimeToString(iTime(s, PERIOD_D1, b), TIME_DATE),
                          DoubleToString(iOpen(s, PERIOD_D1, b), dg), DoubleToString(iHigh(s, PERIOD_D1, b), dg),
                          DoubleToString(iLow(s, PERIOD_D1, b), dg), DoubleToString(iClose(s, PERIOD_D1, b), dg)));
      Out(StringFormat("LEVELS %s PWH=%s PWL=%s", s, DoubleToString(iHigh(s, PERIOD_W1, 1), dg), DoubleToString(iLow(s, PERIOD_W1, 1), dg)));
     }
   MqlCalendarValue v[];
   datetime from = TimeTradeServer() - 3600, to = TimeTradeServer() + 72 * 3600;
   int cnt = 0, err = 0;
   for(int w = 0; w < 30; w++)
     {
      ResetLastError();
      cnt = CalendarValueHistory(v, from, to);
      err = GetLastError();
      if(cnt > 0 && err == 0) break;
      Sleep(1000);
     }
   int shown = 0;
   for(int i = 0; i < cnt; i++)
     {
      MqlCalendarEvent ev; if(!CalendarEventById(v[i].event_id, ev)) continue;
      if(ev.importance < CALENDAR_IMPORTANCE_MODERATE) continue;
      MqlCalendarCountry co; if(!CalendarCountryById(ev.country_id, co)) continue;
      if(co.currency != "USD" && co.currency != "EUR" && co.currency != "JPY" && co.currency != "GBP" && co.currency != "CNY") continue;
      Out(StringFormat("NEWS %s %s %s %s", TimeToString(v[i].time), co.currency,
                       ev.importance == CALENDAR_IMPORTANCE_HIGH ? "HIGH" : "MED", ev.name)); shown++;
     }
   Out(StringFormat("NEWS total_values=%d shown=%d err=%d", cnt, shown, err));
   if(g_h != INVALID_HANDLE) FileClose(g_h);
  }
