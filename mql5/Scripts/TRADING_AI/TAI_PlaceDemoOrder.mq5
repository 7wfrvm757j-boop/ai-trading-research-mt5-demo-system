//+------------------------------------------------------------------+
//| TAI_PlaceDemoOrder.mq5                                           |
//| Places ONE XAUUSD order on a DEMO account from an analysis plan. |
//| Hard rules: demo only, XAUUSD only, SL mandatory, pending orders |
//| expire. Default lot 0.01 with risk <= 0.5%. A larger lot the     |
//| user asked for: at most 0.10 and risk <= 25 USD.                 |
//| Result appended to Common\Files\TAI_analyst\orders.txt           |
//+------------------------------------------------------------------+
#property script_show_inputs
#property strict
#include <Trade\Trade.mqh>

enum TaiOrd { ORD_BUY_LIMIT = 0, ORD_SELL_LIMIT = 1, ORD_BUY_MARKET = 2, ORD_SELL_MARKET = 3 };
input TaiOrd InpType      = ORD_SELL_LIMIT;
input double InpPrice     = 0;      // limit price (ignored for market)
input double InpSL        = 0;      // mandatory
input double InpTP        = 0;
input int    InpExpireMin = 480;    // pending order lifetime
input long   InpMagic     = 2026100;
input double InpLots      = 0.01;   // above 0.01 only when the user asked for it
input long   InpReplace   = 0;      // after success delete pending orders with this magic, 0 = none
input string InpComment   = "TAI analyst plan";

void Out(const string s)
  {
   Print("TAI_PlaceDemoOrder: ", s);
   int h = FileOpen("TAI_analyst\\orders.txt", FILE_READ | FILE_WRITE | FILE_ANSI | FILE_TXT | FILE_COMMON);
   if(h == INVALID_HANDLE) return;
   FileSeek(h, 0, SEEK_END);
   FileWriteString(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + " " + s + "\n");
   FileClose(h);
  }

void OnStart()
  {
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO) { Out("REFUSED: not a demo account"); return; }
   if(!SymbolSelect("XAUUSD", true)) { Out("REFUSED: XAUUSD not available"); return; }
   if(InpSL <= 0) { Out("REFUSED: no stop loss"); return; }
   for(int w = 0; w < 30 && !TerminalInfoInteger(TERMINAL_CONNECTED); w++) Sleep(1000);
   MqlTick t; if(!SymbolInfoTick("XAUUSD", t) || t.bid <= 0) { Out("REFUSED: no live quote"); return; }
   if(TimeCurrent() - t.time > 120) { Out("REFUSED: quote is stale (market closed?)"); return; }
   bool buy = (InpType == ORD_BUY_LIMIT || InpType == ORD_BUY_MARKET);
   bool mkt = (InpType == ORD_BUY_MARKET || InpType == ORD_SELL_MARKET);
   double entry = mkt ? (buy ? t.ask : t.bid) : InpPrice;
   if(entry <= 0) { Out("REFUSED: no entry price"); return; }
   if(buy && InpSL >= entry) { Out("REFUSED: SL must be below entry for BUY"); return; }
   if(!buy && InpSL <= entry) { Out("REFUSED: SL must be above entry for SELL"); return; }
   if(InpTP > 0 && ((buy && InpTP <= entry) || (!buy && InpTP >= entry))) { Out("REFUSED: TP on wrong side"); return; }
   if(!mkt && ((InpType == ORD_BUY_LIMIT && entry >= t.ask) || (InpType == ORD_SELL_LIMIT && entry <= t.bid)))
     { Out(StringFormat("REFUSED: limit price %.2f is on the wrong side of market bid=%.2f ask=%.2f", entry, t.bid, t.ask)); return; }
   double lots = NormalizeDouble(InpLots, 2);
   if(lots < 0.01 || lots > 0.10) { Out("REFUSED: lot must be 0.01-0.10"); return; }
   double contract = SymbolInfoDouble("XAUUSD", SYMBOL_TRADE_CONTRACT_SIZE);
   double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   double riskUsd = lots * contract * (MathAbs(entry - InpSL) + (t.ask - t.bid));
   double riskPct = riskUsd / bal * 100.0;
   if(lots > 0.01 && riskUsd > 25.0) { Out(StringFormat("REFUSED: risk %.2f USD > 25 USD", riskUsd)); return; }
   if(lots <= 0.01 && riskPct > 0.5) { Out(StringFormat("REFUSED: risk %.2f%% > 0.5%% (%.2f USD)", riskPct, riskUsd)); return; }
   CTrade tr; tr.SetExpertMagicNumber(InpMagic); tr.SetDeviationInPoints(30);
   bool ok;
   datetime exp = TimeCurrent() + InpExpireMin * 60;
   if(InpType == ORD_BUY_LIMIT)       ok = tr.BuyLimit(lots, entry, "XAUUSD", InpSL, InpTP, ORDER_TIME_SPECIFIED, exp, InpComment);
   else if(InpType == ORD_SELL_LIMIT) ok = tr.SellLimit(lots, entry, "XAUUSD", InpSL, InpTP, ORDER_TIME_SPECIFIED, exp, InpComment);
   else if(InpType == ORD_BUY_MARKET) ok = tr.Buy(lots, "XAUUSD", 0, InpSL, InpTP, InpComment);
   else                               ok = tr.Sell(lots, "XAUUSD", 0, InpSL, InpTP, InpComment);
   if(!ok && (InpType == ORD_BUY_LIMIT || InpType == ORD_SELL_LIMIT) && tr.ResultRetcode() == TRADE_RETCODE_INVALID_EXPIRATION)
     ok = (InpType == ORD_BUY_LIMIT) ? tr.BuyLimit(lots, entry, "XAUUSD", InpSL, InpTP, ORDER_TIME_GTC, 0, InpComment)
                                     : tr.SellLimit(lots, entry, "XAUUSD", InpSL, InpTP, ORDER_TIME_GTC, 0, InpComment);
   Out(StringFormat("%s type=%d lots=%.2f entry=%.2f sl=%.2f tp=%.2f risk=%.2fUSD(%.3f%%) retcode=%u order=%I64u deal=%I64u price=%.2f bid=%.2f ask=%.2f",
       ok ? "PLACED" : "FAILED", (int)InpType, lots, entry, InpSL, InpTP, riskUsd, riskPct, tr.ResultRetcode(),
       tr.ResultOrder(), tr.ResultDeal(), tr.ResultPrice(), t.bid, t.ask));
   if(!ok || InpReplace <= 0 || InpReplace == InpMagic) return;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong o = OrderGetTicket(i);
      if(o == 0 || OrderGetInteger(ORDER_MAGIC) != InpReplace || OrderGetString(ORDER_SYMBOL) != "XAUUSD") continue;
      bool del = tr.OrderDelete(o);
      Out(StringFormat("%s old order=%I64u magic=%I64d", del ? "DELETED" : "DELETE_FAILED", o, InpReplace));
     }
  }
