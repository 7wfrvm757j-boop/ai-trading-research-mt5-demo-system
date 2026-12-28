//+------------------------------------------------------------------+
//| TAI_ExportBars.mq5  (read-only)                                  |
//| Writes XAUUSD M15 and H1 bars to Common\Files\TAI_analyst\       |
//| for analysis/xau_analyst.py --mt5-dir. Sends no orders.          |
//+------------------------------------------------------------------+
#property script_show_inputs
#property strict
input int InpM15Bars = 3000;
input int InpH1Bars  = 3000;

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
