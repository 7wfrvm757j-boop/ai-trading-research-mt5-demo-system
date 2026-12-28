//+------------------------------------------------------------------+
//| TAI_ExportBars.mq5  (read-only)                                  |
//| Writes XAUUSD M15 and H1 bars to Common\Files\TAI_analyst\       |
//| for analysis/xau_analyst.py --mt5-dir. Sends no orders.          |
//+------------------------------------------------------------------+
#property script_show_inputs
#property strict
input int InpM15Bars = 3000;
input int InpH1Bars  = 3000;
input int InpM5Bars  = 300;

bool Dump(const ENUM_TIMEFRAMES tf, const int n, const string name)
  {
   MqlRates r[]; ArraySetAsSeries(r, false);
   int got = CopyRates("XAUUSD", tf, 0, n, r);
   if(got <= 0) { PrintFormat("TAI_ExportBars: CopyRates %s failed err=%d", name, GetLastError()); return(false); }
   int h = FileOpen("TAI_analyst\\" + name, FILE_WRITE | FILE_ANSI | FILE_TXT | FILE_COMMON);
   if(h == INVALID_HANDLE) return(false);
   FileWriteString(h, "time,open,high,low,close,spread\n");
   for(int i = 0; i < got; i++)
      FileWriteString(h, StringFormat("%s,%.2f,%.2f,%.2f,%.2f,%d\n", TimeToString(r[i].time, TIME_DATE | TIME_MINUTES),
                      r[i].open, r[i].high, r[i].low, r[i].close, r[i].spread));
   FileClose(h);
   PrintFormat("TAI_ExportBars: %s %d bars, last %s", name, got, TimeToString(r[got - 1].time));
   return(true);
  }

void OnStart()
  {
   SymbolSelect("XAUUSD", true);
   // wait for the server connection, a fresh tick and synchronized series (data must not be stale)
   for(int w = 0; w < 90; w++)
     {
      MqlTick tk;
      bool fresh = TerminalInfoInteger(TERMINAL_CONNECTED) && SymbolInfoTick("XAUUSD", tk) && TimeCurrent() - tk.time < 60
                   && TimeTradeServer() - tk.time < 120;
      if(fresh && SeriesInfoInteger("XAUUSD", PERIOD_M15, SERIES_SYNCHRONIZED) && SeriesInfoInteger("XAUUSD", PERIOD_H1, SERIES_SYNCHRONIZED)) break;
      Sleep(1000);
     }
   Sleep(2000);
   Dump(PERIOD_M15, InpM15Bars, "xau_m15.csv");
   Dump(PERIOD_H1,  InpH1Bars,  "xau_h1.csv");
   Dump(PERIOD_M5,  InpM5Bars,  "xau_m5.csv");
   // account snapshot (no login / server written): balance, equity, open positions, orders, today's deals
   int a = FileOpen("TAI_analyst\\account.txt", FILE_WRITE | FILE_ANSI | FILE_TXT | FILE_COMMON);
   if(a != INVALID_HANDLE)
     {
      FileWriteString(a, StringFormat("time=%s mode=%s balance=%.2f equity=%.2f\n", TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS),
                      AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO ? "DEMO" : "NOT_DEMO",
                      AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY)));
      for(int i = 0; i < PositionsTotal(); i++)
        {
         ulong t = PositionGetTicket(i); if(t == 0) continue;
         FileWriteString(a, StringFormat("POS %s %s %.2f open=%.2f sl=%.2f tp=%.2f profit=%.2f magic=%I64d time=%s\n", PositionGetString(POSITION_SYMBOL),
                         PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? "BUY" : "SELL", PositionGetDouble(POSITION_VOLUME),
                         PositionGetDouble(POSITION_PRICE_OPEN), PositionGetDouble(POSITION_SL), PositionGetDouble(POSITION_TP),
                         PositionGetDouble(POSITION_PROFIT), PositionGetInteger(POSITION_MAGIC), TimeToString((datetime)PositionGetInteger(POSITION_TIME))));
        }
      for(int i = 0; i < OrdersTotal(); i++)
        {
         ulong t = OrderGetTicket(i); if(t == 0) continue;
         FileWriteString(a, StringFormat("ORD %s type=%d %.2f price=%.2f sl=%.2f tp=%.2f magic=%I64d\n", OrderGetString(ORDER_SYMBOL), (int)OrderGetInteger(ORDER_TYPE),
                         OrderGetDouble(ORDER_VOLUME_CURRENT), OrderGetDouble(ORDER_PRICE_OPEN), OrderGetDouble(ORDER_SL), OrderGetDouble(ORDER_TP), OrderGetInteger(ORDER_MAGIC)));
        }
      MqlDateTime d; TimeToStruct(TimeCurrent(), d); d.hour = 0; d.min = 0; d.sec = 0;
      if(HistorySelect(StructToTime(d), TimeCurrent() + 60))
         for(int i = 0; i < HistoryDealsTotal(); i++)
           {
            ulong t = HistoryDealGetTicket(i); if(t == 0) continue;
            if(HistoryDealGetInteger(t, DEAL_TYPE) > DEAL_TYPE_SELL) continue;
            FileWriteString(a, StringFormat("DEAL %s %s %s %.2f price=%.2f profit=%.2f magic=%I64d\n", TimeToString((datetime)HistoryDealGetInteger(t, DEAL_TIME), TIME_DATE | TIME_SECONDS),
                            HistoryDealGetInteger(t, DEAL_TYPE) == DEAL_TYPE_BUY ? "BUY" : "SELL", HistoryDealGetInteger(t, DEAL_ENTRY) == DEAL_ENTRY_IN ? "IN" : "OUT",
                            HistoryDealGetDouble(t, DEAL_VOLUME), HistoryDealGetDouble(t, DEAL_PRICE), HistoryDealGetDouble(t, DEAL_PROFIT), HistoryDealGetInteger(t, DEAL_MAGIC)));
           }
      FileClose(a);
     }
   MqlTick t;
   if(SymbolInfoTick("XAUUSD", t))
     {
      int h = FileOpen("TAI_analyst\\xau_tick.txt", FILE_WRITE | FILE_ANSI | FILE_TXT | FILE_COMMON);
      if(h != INVALID_HANDLE)
        {
         FileWriteString(h, StringFormat("%s bid=%.2f ask=%.2f\n", TimeToString(t.time, TIME_DATE | TIME_SECONDS), t.bid, t.ask));
         FileClose(h);
        }
     }
  }
