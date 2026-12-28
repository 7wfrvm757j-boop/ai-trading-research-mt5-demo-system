//+------------------------------------------------------------------+
//| TAI_Replay.mq5 - TESTER ONLY. Trades a signal list on the MT5    |
//| tester's real ticks, to check the terminal's own simulator.      |
//| In : Common\Files\AURELIA\signals_<tag>.csv                      |
//|      time,dir,limit,entry,sl,tp,expiry_min,dist,rr               |
//| Out: Common\Files\AURELIA\replay_<tag>.csv  time,dir,open,profit |
//+------------------------------------------------------------------+
#property strict
#include <Trade\Trade.mqh>
input int    InpSet = 0;            // 0 RETEST, 1 VOLBRK, 2 SWEEP, 3 PULLBACK
string TAGS[4] = {"RETEST", "VOLBRK", "SWEEP", "PULLBACK"}, InpTag;
input double InpLot = 0.01;
struct Sig { long t; int d, lim; double e, sl, tp; int ex; };
Sig S[]; int nx = 0, sent = 0, bad = 0; CTrade T; datetime cancelAt = 0;
int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER) || InpSet < 0 || InpSet > 3) return(INIT_FAILED);
   InpTag = TAGS[InpSet];
   int h = FileOpen("AURELIA\\signals_" + InpTag + ".csv", FILE_READ | FILE_TXT | FILE_ANSI | FILE_COMMON); if(h == INVALID_HANDLE) return(INIT_FAILED);
   while(!FileIsEnding(h))
     {
      string p[]; if(StringSplit(FileReadString(h), ',', p) < 9) continue; int n = ArraySize(S); ArrayResize(S, n + 1, 1000);
      S[n].t = StringToInteger(p[0]); S[n].d = (int)StringToInteger(p[1]); S[n].lim = (int)StringToInteger(p[2]); S[n].e = StringToDouble(p[3]); S[n].sl = StringToDouble(p[4]); S[n].tp = StringToDouble(p[5]); S[n].ex = (int)StringToInteger(p[6]);
     }
   FileClose(h); T.SetExpertMagicNumber(2026301); T.SetDeviationInPoints(100); return(INIT_SUCCEEDED);
  }
void OnTick()
  {
   MqlTick q; if(!SymbolInfoTick(_Symbol, q)) return; long now = q.time;
   if(PositionsTotal() > 0 && PositionSelect(_Symbol))
     { long o = PositionGetInteger(POSITION_TIME); if(now >= o + 480 * 60 || now >= o - o % 86400 + 81900) T.PositionClose(_Symbol); return; }
   if(OrdersTotal() > 0) { if(now >= (long)cancelAt) T.OrderDelete(OrderGetTicket(0)); return; }
   while(nx < ArraySize(S) && S[nx].t < now - 600) nx++;
   if(nx >= ArraySize(S) || now < S[nx].t) return;
   Sig s = S[nx++]; bool ok;
   if(s.lim) { ok = s.d > 0 ? T.BuyLimit(InpLot, s.e, _Symbol, s.sl, s.tp) : T.SellLimit(InpLot, s.e, _Symbol, s.sl, s.tp); cancelAt = (datetime)(s.t + s.ex * 60); }
   else ok = s.d > 0 ? T.Buy(InpLot, _Symbol, 0, s.sl, s.tp) : T.Sell(InpLot, _Symbol, 0, s.sl, s.tp);
   if(ok) sent++; else bad++;
  }
void OnDeinit(const int reason)
  {
   HistorySelect(0, TimeCurrent() + 86400); int h = FileOpen("AURELIA\\replay_" + InpTag + ".csv", FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON); if(h == INVALID_HANDLE) return;
   double sum = 0; int n = 0; long t = 0; double o = 0; int d = 0;
   for(int i = 0; i < HistoryDealsTotal(); i++)
     {
      ulong k = HistoryDealGetTicket(i); long e = HistoryDealGetInteger(k, DEAL_ENTRY), ty = HistoryDealGetInteger(k, DEAL_TYPE); if(ty != DEAL_TYPE_BUY && ty != DEAL_TYPE_SELL) continue;
      if(e == DEAL_ENTRY_IN) { t = HistoryDealGetInteger(k, DEAL_TIME); o = HistoryDealGetDouble(k, DEAL_PRICE); d = ty == DEAL_TYPE_BUY ? 1 : -1; continue; }
      double p = HistoryDealGetDouble(k, DEAL_PROFIT) + HistoryDealGetDouble(k, DEAL_SWAP) + HistoryDealGetDouble(k, DEAL_COMMISSION); sum += p; n++;
      FileWriteString(h, StringFormat("%I64d,%d,%.2f,%.2f\n", t, d, o, p));
     }
   FileWriteString(h, StringFormat("TOTAL,%d,%.2f,sent %d,failed %d,signals %d\n", n, sum, sent, bad, ArraySize(S))); FileClose(h);
  }
