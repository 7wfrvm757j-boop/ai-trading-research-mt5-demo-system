//+------------------------------------------------------------------+
//| TAI_OrderTest.mq5 — checks the order mechanism on a DEMO account. |
//| XAUUSD only, 0.01 lot only, SL always set, risk <= 0.5% balance.  |
//| Refuses to run on any non-demo account.                           |
//| Modes:                                                            |
//|  1 FULL  : market buy -> verify -> modify SL/TP -> pending limit  |
//|            -> delete -> close -> verify history                   |
//|  2 OPEN  : market buy 0.01 with magic InpMagic, left open         |
//|            (for the EA restart test)                              |
//|  3 CLOSE : close every XAUUSD position of magic InpMagic          |
//| Output: Common\Files\TAI_ordertest.txt (appended)                 |
//+------------------------------------------------------------------+
#property copyright "TRADING_AI_PROJECT"
#property version   "1.00"
#property script_show_inputs false
#include <Trade\Trade.mqh>

input int    InpMode    = 1;
input long   InpMagic   = 2026099;
input double InpSlUsd   = 5.0;      // SL distance in price (0.01 lot -> 5 USD)
input double InpTpUsd   = 5.0;

CTrade g_t;
int    g_h = INVALID_HANDLE;
int    g_fail = 0;

void Out(const string s)
  {
   string line = TimeToString(TimeTradeServer(), TIME_DATE | TIME_SECONDS) + " " + s;
   Print(line);
   if(g_h != INVALID_HANDLE) FileWriteString(g_h, line + "\r\n");
  }
void Check(const bool ok, const string what) { Out((ok ? "PASS " : "FAIL ") + what); if(!ok) g_fail++; }

ulong FindPosition()
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t != 0 && PositionGetInteger(POSITION_MAGIC) == InpMagic && PositionGetString(POSITION_SYMBOL) == "XAUUSD") return(t);
     }
   return(0);
  }

void OnStart()
  {
   for(int w = 0; w < 120 && (!TerminalInfoInteger(TERMINAL_CONNECTED) || AccountInfoDouble(ACCOUNT_BALANCE) <= 0); w++) Sleep(500);
   g_h = FileOpen("TAI_ordertest.txt", FILE_READ | FILE_WRITE | FILE_TXT | FILE_COMMON | FILE_ANSI | FILE_SHARE_READ);
   if(g_h != INVALID_HANDLE) FileSeek(g_h, 0, SEEK_END);
   string sym = "XAUUSD";
   Out(StringFormat("=== TAI_OrderTest mode=%d magic=%I64d", InpMode, InpMagic));
   if((ENUM_ACCOUNT_TRADE_MODE)AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO)
     { Out("ABORT: account is not DEMO. Nothing sent."); FileClose(g_h); return; }
   Out(StringFormat("account=DEMO server=%s balance=%.2f connected=%d terminal_algo=%d mql_trade=%d expert_allowed=%d",
       AccountInfoString(ACCOUNT_SERVER), AccountInfoDouble(ACCOUNT_BALANCE), (int)TerminalInfoInteger(TERMINAL_CONNECTED),
       (int)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED), (int)MQLInfoInteger(MQL_TRADE_ALLOWED), (int)AccountInfoInteger(ACCOUNT_TRADE_EXPERT)));
   SymbolSelect(sym, true);
   g_t.SetExpertMagicNumber(InpMagic);
   g_t.SetDeviationInPoints(30);
   g_t.SetTypeFillingBySymbol(sym);
   int dg = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);

   if(InpMode == 3)
     {
      ulong t;
      int n = 0;
      while((t = FindPosition()) != 0 && n < 10)
        {
         bool ok = g_t.PositionClose(t);
         Check(ok && g_t.ResultRetcode() == TRADE_RETCODE_DONE, StringFormat("close ticket %I64u retcode=%u price=%s", t, g_t.ResultRetcode(), DoubleToString(g_t.ResultPrice(), dg)));
         n++;
         Sleep(500);
        }
      Check(FindPosition() == 0, "no position of magic left");
      Out(StringFormat("=== RESULT mode=3 failures=%d", g_fail));
      FileClose(g_h);
      return;
     }

   //--- risk guard: 0.01 lot with InpSlUsd stop must be <= 0.5% of balance
   double ask = SymbolInfoDouble(sym, SYMBOL_ASK), bid = SymbolInfoDouble(sym, SYMBOL_BID);
   double loss = 0;
   if(!OrderCalcProfit(ORDER_TYPE_BUY, sym, 0.01, ask, ask - InpSlUsd, loss)) { Out("ABORT: OrderCalcProfit failed"); FileClose(g_h); return; }
   double cap = AccountInfoDouble(ACCOUNT_BALANCE) * 0.005;
   Out(StringFormat("quote bid=%s ask=%s spread=%d ; risk of 0.01 lot = %.2f USD, cap 0.5%% = %.2f USD", DoubleToString(bid, dg),
       DoubleToString(ask, dg), (int)SymbolInfoInteger(sym, SYMBOL_SPREAD), MathAbs(loss), cap));
   if(MathAbs(loss) > cap) { Out("ABORT: test trade would exceed 0.5% risk. Nothing sent."); FileClose(g_h); return; }
   if(FindPosition() != 0) { Out("ABORT: a position with this magic already exists"); FileClose(g_h); return; }

   //--- 1. market buy with SL/TP
   double sl = NormalizeDouble(ask - InpSlUsd, dg), tp = NormalizeDouble(ask + InpTpUsd, dg);
   uint t0 = GetTickCount();
   bool ok = g_t.Buy(0.01, sym, 0, sl, tp, InpMode == 2 ? "TAI restart test" : "TAI order test");
   Check(ok && g_t.ResultRetcode() == TRADE_RETCODE_DONE, StringFormat("market BUY 0.01 retcode=%u (%s) fill=%s deal=%I64u order=%I64u latency_ms=%u",
         g_t.ResultRetcode(), g_t.ResultRetcodeDescription(), DoubleToString(g_t.ResultPrice(), dg), g_t.ResultDeal(), g_t.ResultOrder(), GetTickCount() - t0));
   Sleep(500);
   ulong pos = FindPosition();
   Check(pos != 0, "position visible in PositionsTotal");
   if(pos == 0) { Out(StringFormat("=== RESULT mode=%d failures=%d", InpMode, g_fail)); FileClose(g_h); return; }
   PositionSelectByTicket(pos);
   double open = PositionGetDouble(POSITION_PRICE_OPEN);
   Check(PositionGetDouble(POSITION_VOLUME) == 0.01, StringFormat("volume=%.2f", PositionGetDouble(POSITION_VOLUME)));
   Check(PositionGetDouble(POSITION_SL) > 0 && PositionGetDouble(POSITION_TP) > 0,
         StringFormat("SL=%s TP=%s set on server (open=%s, slippage=%s)", DoubleToString(PositionGetDouble(POSITION_SL), dg),
                      DoubleToString(PositionGetDouble(POSITION_TP), dg), DoubleToString(open, dg), DoubleToString(open - ask, dg)));
   if(InpMode == 2)
     {
      Out(StringFormat("left OPEN for restart test: ticket=%I64u magic=%I64d", pos, InpMagic));
      Out(StringFormat("=== RESULT mode=2 failures=%d", g_fail));
      FileClose(g_h);
      return;
     }

   //--- 2. modify SL/TP (tighter SL -> smaller risk)
   double nsl = NormalizeDouble(open - InpSlUsd * 0.8, dg), ntp = NormalizeDouble(open + InpTpUsd * 1.2, dg);
   ok = g_t.PositionModify(pos, nsl, ntp);
   Sleep(300);
   PositionSelectByTicket(pos);
   Check(ok && MathAbs(PositionGetDouble(POSITION_SL) - nsl) < _Point * 2 && MathAbs(PositionGetDouble(POSITION_TP) - ntp) < _Point * 2,
         StringFormat("modify SL/TP retcode=%u -> SL=%s TP=%s", g_t.ResultRetcode(), DoubleToString(PositionGetDouble(POSITION_SL), dg),
                      DoubleToString(PositionGetDouble(POSITION_TP), dg)));

   //--- 3. pending buy limit far below market, then delete
   double lp = NormalizeDouble(bid - 100.0, dg);
   ok = g_t.BuyLimit(0.01, lp, sym, NormalizeDouble(lp - InpSlUsd, dg), NormalizeDouble(lp + InpTpUsd, dg), ORDER_TIME_GTC, 0, "TAI pending test");
   ulong ord = g_t.ResultOrder();
   Check(ok && g_t.ResultRetcode() == TRADE_RETCODE_DONE, StringFormat("pending BUY LIMIT at %s retcode=%u order=%I64u", DoubleToString(lp, dg), g_t.ResultRetcode(), ord));
   Sleep(300);
   Check(OrderSelect(ord), "pending order visible in OrdersTotal");
   ok = g_t.OrderDelete(ord);
   Sleep(300);
   Check(ok && !OrderSelect(ord), StringFormat("pending order deleted retcode=%u", g_t.ResultRetcode()));

   //--- 4. close position
   ok = g_t.PositionClose(pos);
   Check(ok && g_t.ResultRetcode() == TRADE_RETCODE_DONE, StringFormat("close retcode=%u price=%s", g_t.ResultRetcode(), DoubleToString(g_t.ResultPrice(), dg)));
   Sleep(800);
   Check(FindPosition() == 0, "position gone");

   //--- 5. history check
   HistorySelectByPosition(pos);
   int deals = HistoryDealsTotal();
   double pl = 0;
   for(int i = 0; i < deals; i++)
     {
      ulong d = HistoryDealGetTicket(i);
      pl += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_SWAP);
     }
   Check(deals == 2, StringFormat("history: %d deals for position, net P/L %.2f USD", deals, pl));
   Out(StringFormat("=== RESULT mode=1 failures=%d", g_fail));
   FileClose(g_h);
  }
