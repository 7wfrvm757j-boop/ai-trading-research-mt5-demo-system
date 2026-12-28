//+------------------------------------------------------------------+
//| TAI_Dump.mq5 - TESTER ONLY. Writes the tester's own XAUUSD data  |
//| as one row per minute: time, bid OHLC, highest ask, lowest ask,  |
//| ticks, average spread. File: Common\Files\AURELIA\m1_<tag>.csv   |
//+------------------------------------------------------------------+
#property strict
input string InpTag = "x";
int h = INVALID_HANDLE; datetime cur = 0; double o, hi, lo, c, ah, al, sp; long n = 0;
int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER) || _Symbol != "XAUUSD") return(INIT_FAILED);
   FolderCreate("AURELIA", FILE_COMMON);
   h = FileOpen("AURELIA\\m1_" + InpTag + ".csv", FILE_WRITE | FILE_ANSI | FILE_TXT | FILE_COMMON);
   return(h == INVALID_HANDLE ? INIT_FAILED : INIT_SUCCEEDED);
  }
void Row() { if(cur > 0 && n > 0) FileWriteString(h, StringFormat("%I64d,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%I64d,%.3f\n", (long)cur, o, hi, lo, c, ah, al, n, sp / n)); }
void OnTick()
  {
   MqlTick t; if(!SymbolInfoTick(_Symbol, t) || t.bid <= 0 || t.ask <= 0) return;
   datetime m = t.time - t.time % 60;
   if(m != cur) { Row(); cur = m; o = hi = lo = t.bid; ah = al = t.ask; n = 0; sp = 0; }
   hi = MathMax(hi, t.bid); lo = MathMin(lo, t.bid); c = t.bid; ah = MathMax(ah, t.ask); al = MathMin(al, t.ask); n++; sp += t.ask - t.bid;
  }
void OnDeinit(const int reason) { if(h != INVALID_HANDLE) { Row(); FileClose(h); } }
