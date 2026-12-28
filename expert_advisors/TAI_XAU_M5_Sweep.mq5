//+------------------------------------------------------------------+
//| TAI_XAU_M5_Sweep.mq5  — EXPERIMENTAL demo scalper (user request  |
//| 2026-12-28: M5, 0.05 lot, demo account only).                    |
//| Idea ("manipulation" / liquidity sweep):                         |
//|  - bias from M15 EMA50 vs EMA200 + price side of EMA50           |
//|  - M5 bar sweeps the high (sell) / low (buy) of the previous     |
//|    InpLookback bars with its wick and CLOSES back inside, with   |
//|    a rejection body  -> market entry in the bias direction        |
//|  - SL beyond the sweep extreme + buffer, TP = InpRR * risk,      |
//|    move to breakeven at +1R, time exit after InpMaxBars          |
//| Guards: DEMO + XAUUSD only, SL always, fixed lot <= 0.10,        |
//| per-trade risk cap, daily loss cap, max trades/day, spread cap.  |
//| NOT validated by the acceptance criteria. Experiment only.       |
//+------------------------------------------------------------------+
#property strict
#property version "0.20"
#include <Trade\Trade.mqh>

input double InpLots        = 0.05;   // used only when InpRiskUsd <= 0
input double InpRiskUsd     = 25.0;   // v0.2: size the lot to this SL risk
input double InpMinLot      = 0.05;
input double InpMaxLot      = 0.10;
input double InpTakeUsd     = 15.0;   // v0.2: close when open profit reaches this (0 = off)
input bool   InpBreakeven   = true;
input double InpMaxRiskPct  = 1.2;    // skip a signal whose SL risk is larger
input double InpDailyLossPct= 3.0;    // stop for the day after this loss
input int    InpMaxTrades   = 10;     // per day
input int    InpLookback    = 12;     // bars whose high/low is the liquidity
input double InpBufAtr      = 0.25;   // SL buffer in M5 ATR
input double InpMinSL       = 1.5;    // USD/oz
input double InpRR          = 2.0;
input int    InpMaxBars     = 12;     // time exit (1 hour)
input bool   InpUseBias     = true;
input int    InpStartHour   = 3;      // server time
input int    InpEndHour     = 21;
input int    InpMaxSpreadPts= 40;
input long   InpMagic       = 2026200;

CTrade g_tr;
int    hAtr, hE50, hE200;
datetime g_lastBar = 0;
string g_log = "TAI_scalp_journal.csv";

void J(const string ev, const string s)
  {
   int h = FileOpen(g_log, FILE_READ | FILE_WRITE | FILE_ANSI | FILE_TXT | FILE_COMMON);
   if(h == INVALID_HANDLE) return;
   FileSeek(h, 0, SEEK_END);
   FileWriteString(h, StringFormat("%s;%s;%.2f;%.2f;%s\n", TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS), ev,
                   AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY), s));
   FileClose(h);
  }

int OnInit()
  {
   bool tester = (bool)MQLInfoInteger(MQL_TESTER);
   if(!tester && AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO) { Print("DEMO only"); return(INIT_FAILED); }
   if(_Symbol != "XAUUSD") { Print("XAUUSD only"); return(INIT_FAILED); }
   if(InpLots > 0.10 || InpMaxLot > 0.10 || InpMinLot > InpMaxLot) { Print("lot cap 0.10"); return(INIT_FAILED); }
   if(tester) g_log = "TESTER_" + g_log;
   g_tr.SetExpertMagicNumber(InpMagic); g_tr.SetDeviationInPoints(30);
   hAtr  = iATR(_Symbol, PERIOD_M5, 14);
   hE50  = iMA(_Symbol, PERIOD_M15, 50, 0, MODE_EMA, PRICE_CLOSE);
   hE200 = iMA(_Symbol, PERIOD_M15, 200, 0, MODE_EMA, PRICE_CLOSE);
   if(!tester) J("INIT", StringFormat("v0.2 lot=%.2f-%.2f riskUsd=%.0f takeUsd=%.0f be=%d | lots=%.2f rr=%.1f lookback=%d maxRisk=%.1f%% dailyLoss=%.1f%%", InpMinLot, InpMaxLot, InpRiskUsd, InpTakeUsd, (int)InpBreakeven, InpLots, InpRR, InpLookback, InpMaxRiskPct, InpDailyLossPct));
   return(INIT_SUCCEEDED);
  }

double Buf(const int h, const int shift) { double b[]; return(CopyBuffer(h, 0, shift, 1, b) == 1 ? b[0] : 0); }

bool OwnPosition(ulong &ticket)
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t && PositionGetInteger(POSITION_MAGIC) == InpMagic && PositionGetString(POSITION_SYMBOL) == _Symbol) { ticket = t; return(true); }
     }
   return(false);
  }

void TodayStats(int &n, double &pnl)
  {
   n = 0; pnl = 0;
   MqlDateTime d; TimeToStruct(TimeCurrent(), d); d.hour = 0; d.min = 0; d.sec = 0;
   if(!HistorySelect(StructToTime(d), TimeCurrent() + 60)) return;
   for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
     {
      ulong t = HistoryDealGetTicket(i);
      if(HistoryDealGetInteger(t, DEAL_MAGIC) != InpMagic) continue;
      long e = HistoryDealGetInteger(t, DEAL_ENTRY);
      if(e == DEAL_ENTRY_IN) n++;
      pnl += HistoryDealGetDouble(t, DEAL_PROFIT) + HistoryDealGetDouble(t, DEAL_SWAP) + HistoryDealGetDouble(t, DEAL_COMMISSION);
     }
  }

void Manage(const ulong t)
  {
   if(!PositionSelectByTicket(t)) return;
   long type = PositionGetInteger(POSITION_TYPE);
   double open = PositionGetDouble(POSITION_PRICE_OPEN), sl = PositionGetDouble(POSITION_SL), tp = PositionGetDouble(POSITION_TP);
   double risk = MathAbs(open - sl);
   double px = (type == POSITION_TYPE_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   // v0.2: take the money at InpTakeUsd
   double prof = PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
   if(InpTakeUsd > 0 && prof >= InpTakeUsd)
     {
      if(g_tr.PositionClose(t)) J("TAKE_USD", StringFormat("ticket=%I64u profit=%.2f", t, prof));
      return;
     }
   // breakeven at +1R (only while SL is still on the losing side)
   bool lossSide = (type == POSITION_TYPE_BUY) ? (sl < open) : (sl > open);
   if(InpBreakeven && lossSide && risk > 0 && ((type == POSITION_TYPE_BUY && px - open >= risk) || (type == POSITION_TYPE_SELL && open - px >= risk)))
     {
      double be = NormalizeDouble(type == POSITION_TYPE_BUY ? open + 0.10 : open - 0.10, _Digits);
      if(g_tr.PositionModify(t, be, tp)) J("BREAKEVEN", StringFormat("ticket=%I64u sl->%.2f", t, be));
     }
   // time exit
   datetime ot = (datetime)PositionGetInteger(POSITION_TIME);
   if(TimeCurrent() - ot >= InpMaxBars * 300)
     {
      double pr = PositionGetDouble(POSITION_PROFIT);
      if(g_tr.PositionClose(t)) J("TIME_EXIT", StringFormat("ticket=%I64u profit=%.2f", t, pr));
     }
  }

void OnTick()
  {
   ulong t = 0;
   bool has = OwnPosition(t);
   if(has) Manage(t);
   datetime bt = iTime(_Symbol, PERIOD_M5, 0);
   if(bt == g_lastBar) return;
   g_lastBar = bt;
   if(has) return;

   MqlDateTime dt; TimeToStruct(TimeCurrent(), dt);
   if(dt.hour < InpStartHour || dt.hour >= InpEndHour) return;
   int n; double pnl; TodayStats(n, pnl);
   double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   if(n >= InpMaxTrades) return;
   if(pnl <= -InpDailyLossPct / 100.0 * bal) { return; }
   if(SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) > InpMaxSpreadPts) return;

   MqlRates r[]; ArraySetAsSeries(r, true);
   if(CopyRates(_Symbol, PERIOD_M5, 1, InpLookback + 1, r) != InpLookback + 1) return;
   double hh = r[1].high, ll = r[1].low;
   for(int i = 2; i <= InpLookback; i++) { hh = MathMax(hh, r[i].high); ll = MathMin(ll, r[i].low); }
   double atr = Buf(hAtr, 1); if(atr <= 0) return;
   double e50 = Buf(hE50, 1), e200 = Buf(hE200, 1);
   double c15 = iClose(_Symbol, PERIOD_M15, 1);
   int bias = 0;
   if(e50 > 0 && e200 > 0) bias = (e50 > e200 && c15 > e50) ? 1 : (e50 < e200 && c15 < e50) ? -1 : 0;

   MqlRates b = r[0];
   double body = MathAbs(b.close - b.open), rng = b.high - b.low;
   int dir = 0; double ext = 0;
   // bearish sweep: wick above the range high, close back below it, bearish candle, upper wick dominant
   if(b.high > hh && b.close < hh && b.close < b.open && (b.high - MathMax(b.open, b.close)) >= 0.4 * rng && rng >= 0.8 * atr) { dir = -1; ext = b.high; }
   if(b.low < ll && b.close > ll && b.close > b.open && (MathMin(b.open, b.close) - b.low) >= 0.4 * rng && rng >= 0.8 * atr) { dir = 1; ext = b.low; }
   if(dir == 0) return;
   if(InpUseBias && dir != bias) { J("SKIP_BIAS", StringFormat("dir=%d bias=%d", dir, bias)); return; }

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK), bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double entry = dir > 0 ? ask : bid;
   double sl = dir > 0 ? ext - InpBufAtr * atr : ext + InpBufAtr * atr;
   double dist = MathAbs(entry - sl);
   if(dist < InpMinSL) { dist = InpMinSL; sl = dir > 0 ? entry - dist : entry + dist; }
   double contract = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE);
   double lots = InpLots;
   if(InpRiskUsd > 0)
     {
      lots = MathFloor(InpRiskUsd / (contract * (dist + (ask - bid))) * 100.0) / 100.0;
      lots = MathMax(InpMinLot, MathMin(InpMaxLot, lots));
     }
   double riskUsd = lots * contract * (dist + (ask - bid));
   if(riskUsd > InpMaxRiskPct / 100.0 * bal) { J("SKIP_RISK", StringFormat("dir=%d dist=%.2f risk=%.2f", dir, dist, riskUsd)); return; }
   sl = NormalizeDouble(sl, _Digits);
   double tp = NormalizeDouble(dir > 0 ? entry + InpRR * dist : entry - InpRR * dist, _Digits);
   bool ok = dir > 0 ? g_tr.Buy(lots, _Symbol, 0, sl, tp, "TAI M5 sweep") : g_tr.Sell(lots, _Symbol, 0, sl, tp, "TAI M5 sweep");
   J(ok ? "ENTRY" : "ENTRY_FAILED", StringFormat("%s lots=%.2f entry=%.2f sl=%.2f tp=%.2f risk=%.2fUSD sweep=%.2f range=[%.2f,%.2f] atr=%.2f retcode=%u",
     dir > 0 ? "BUY" : "SELL", lots, g_tr.ResultPrice(), sl, tp, riskUsd, ext, ll, hh, atr, g_tr.ResultRetcode()));
  }

void OnTradeTransaction(const MqlTradeTransaction &tx, const MqlTradeRequest &rq, const MqlTradeResult &rs)
  {
   if(tx.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(!HistoryDealSelect(tx.deal) || HistoryDealGetInteger(tx.deal, DEAL_MAGIC) != InpMagic) return;
   if(HistoryDealGetInteger(tx.deal, DEAL_ENTRY) == DEAL_ENTRY_OUT)
      J("EXIT", StringFormat("price=%.2f profit=%.2f", HistoryDealGetDouble(tx.deal, DEAL_PRICE), HistoryDealGetDouble(tx.deal, DEAL_PROFIT)));
  }
