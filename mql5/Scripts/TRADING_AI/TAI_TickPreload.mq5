//+------------------------------------------------------------------+
//| TAI_TickPreload.mq5 — READ-ONLY. Downloads XAUUSD real-tick      |
//| history month by month into the terminal's tick base, so the     |
//| Strategy Tester "every tick based on real ticks" model can run   |
//| without a long download. Sends no orders.                        |
//| Progress: Common\Files\TAI_tickpreload.txt                       |
//+------------------------------------------------------------------+
#property copyright "TRADING_AI_PROJECT"
#property version   "1.00"
#property script_show_inputs false

input string   InpSymbol = "XAUUSD";
input datetime InpFrom   = D'2023.01.01';

void OnStart()
  {
   for(int w = 0; w < 120 && !TerminalInfoInteger(TERMINAL_CONNECTED); w++) Sleep(500);
   SymbolSelect(InpSymbol, true);
   datetime to = TimeCurrent();
   MqlDateTime s; TimeToStruct(InpFrom, s); s.day = 1; s.hour = 0; s.min = 0; s.sec = 0;
   datetime m0 = StructToTime(s);
   long total = 0;
   while(m0 < to && !IsStopped())
     {
      TimeToStruct(m0, s); s.mon++; if(s.mon > 12) { s.mon = 1; s.year++; }
      datetime m1 = StructToTime(s);
      MqlTick ticks[];
      int n = -1, err = 0;
      uint t0 = GetTickCount();
      for(int a = 0; a < 60 && !IsStopped(); a++)          // up to ~10 min per month
        {
         ResetLastError();
         n = CopyTicksRange(InpSymbol, ticks, COPY_TICKS_ALL, (ulong)m0 * 1000, (ulong)MathMin(m1, to) * 1000 - 1);
         err = GetLastError();
         if(n > 0 && err == 0) break;
         Sleep(10000);
        }
      total += MathMax(n, 0);
      int h = FileOpen("TAI_tickpreload.txt", FILE_READ | FILE_WRITE | FILE_TXT | FILE_COMMON | FILE_ANSI | FILE_SHARE_READ);
      if(h != INVALID_HANDLE)
        {
         FileSeek(h, 0, SEEK_END);
         FileWriteString(h, StringFormat("%s %s month=%s ticks=%d err=%d sec=%u total=%I64d\r\n", TimeToString(TimeLocal(), TIME_DATE | TIME_SECONDS),
                         InpSymbol, TimeToString(m0, TIME_DATE), n, err, (GetTickCount() - t0) / 1000, total));
         FileClose(h);
        }
      ArrayFree(ticks);
      m0 = m1;
     }
   int h = FileOpen("TAI_tickpreload.txt", FILE_READ | FILE_WRITE | FILE_TXT | FILE_COMMON | FILE_ANSI | FILE_SHARE_READ);
   if(h != INVALID_HANDLE) { FileSeek(h, 0, SEEK_END); FileWriteString(h, StringFormat("DONE total=%I64d\r\n", total)); FileClose(h); }
  }
