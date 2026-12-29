//+------------------------------------------------------------------+
//| TAI_DumpM5.mq5 - TESTER ONLY. Writes every closed M5 bar with    |
//| the bar's own tick volume: time, open, high, low, close, volume. |
//| File: Common\Files\AURELIA\m5_<tag>.csv. Sends no orders.        |
//+------------------------------------------------------------------+
#property strict
input string InpTag = "x";
int h = INVALID_HANDLE; datetime last = 0;
int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER) || _Symbol != "XAUUSD") return(INIT_FAILED);
   FolderCreate("AURELIA", FILE_COMMON); h = FileOpen("AURELIA\\m5_" + InpTag + ".csv", FILE_WRITE | FILE_ANSI | FILE_TXT | FILE_COMMON);
   return(h == INVALID_HANDLE ? INIT_FAILED : INIT_SUCCEEDED);
  }
void OnTick()
  {
   MqlRates r[]; datetime b = iTime(_Symbol, PERIOD_M5, 0); if(b == last) return;
   int n = CopyRates(_Symbol, PERIOD_M5, last == 0 ? 1 : 0, last == 0 ? 100000 : 300, r);   // first call: also the bars before the test begins
   for(int i = 0; i < n; i++) if(r[i].time > (last == 0 ? 0 : last - 1) && r[i].time < b) FileWriteString(h, StringFormat("%I64d,%.2f,%.2f,%.2f,%.2f,%I64d\n", (long)r[i].time, r[i].open, r[i].high, r[i].low, r[i].close, r[i].tick_volume));
   last = b;
  }
void OnDeinit(const int reason) { if(h != INVALID_HANDLE) FileClose(h); }
