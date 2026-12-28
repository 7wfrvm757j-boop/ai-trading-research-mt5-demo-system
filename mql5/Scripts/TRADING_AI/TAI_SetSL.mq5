//+------------------------------------------------------------------+
//| TAI_SetSL.mq5 - DEMO only. Puts one stop loss on manually opened |
//| XAUUSD positions (magic 0) that have none. Opens, closes and     |
//| loosens nothing; an existing stop or target is left as it is.    |
//+------------------------------------------------------------------+
#property script_show_inputs
#property strict
#include <Trade\Trade.mqh>
input double InpBuySL  = 0;   // stop for BUY positions, 0 = skip
input double InpSellSL = 0;   // stop for SELL positions, 0 = skip

void Out(const string s)
  {
   Print("TAI_SetSL: ", s);
   int h = FileOpen("TAI_analyst\\orders.txt", FILE_READ | FILE_WRITE | FILE_ANSI | FILE_TXT | FILE_COMMON);
   if(h == INVALID_HANDLE) return;
   FileSeek(h, 0, SEEK_END); FileWriteString(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + " SETSL " + s + "\n"); FileClose(h);
  }

void OnStart()
  {
   for(int w = 0; w < 30 && !TerminalInfoInteger(TERMINAL_CONNECTED); w++) Sleep(1000);
   Sleep(2000);                                  // let positions synchronise
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO) { Out("REFUSED: not a demo account"); return; }
   MqlTick t; if(!SymbolInfoTick("XAUUSD", t) || t.bid <= 0) { Out("REFUSED: no quote"); return; }
   CTrade tr; int seen = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong k = PositionGetTicket(i);
      if(k == 0 || PositionGetString(POSITION_SYMBOL) != "XAUUSD" || PositionGetInteger(POSITION_MAGIC) != 0) continue;
      seen++;
      bool buy = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY;
      double sl = buy ? InpBuySL : InpSellSL, old = PositionGetDouble(POSITION_SL), op = PositionGetDouble(POSITION_PRICE_OPEN), lot = PositionGetDouble(POSITION_VOLUME);
      string id = StringFormat("%s %.2f open=%.2f", buy ? "BUY" : "SELL", lot, op);
      if(old > 0) { Out(id + StringFormat(" already has sl=%.2f", old)); continue; }
      if(sl <= 0) { Out(id + " skipped, no stop given"); continue; }
      if(buy ? sl >= t.bid : sl <= t.ask) { Out(id + StringFormat(" REFUSED: price bid=%.2f is already past %.2f", t.bid, sl)); continue; }
      bool ok = tr.PositionModify(k, sl, PositionGetDouble(POSITION_TP));
      PositionSelectByTicket(k);
      Out(id + StringFormat(" %s sl=%.2f loss_at_sl=%.2f retcode=%u bid=%.2f", ok ? "SET" : "FAILED", PositionGetDouble(POSITION_SL), (buy ? sl - op : op - sl) * lot * 100.0, tr.ResultRetcode(), t.bid));
     }
   if(seen == 0) Out("no manual XAUUSD positions open");
  }
