//+------------------------------------------------------------------+
//| TAI_XAU_Multi.mq5 - EXPERIMENTAL multi-setup XAUUSD demo robot   |
//| Attach to XAUUSD M5. One position at a time. Setups:             |
//|  1 SWEEP  M5 sweep of the last N bars + rejection (from M5_Sweep)|
//|  2 LONDON first 15 min range of 10:00 server: break, retest      |
//|  3 NY     same rule for 16:30 server                             |
//|  4 CRT    M15 candle range theory: sweep of candle 1 by candle 2,|
//|           close back inside, target = other end of candle 1      |
//|  5 PDHL   M15 sweep of previous day high/low, close back inside  |
//| Guards: DEMO + XAUUSD only, SL always, lot sized to InpRiskUsd,  |
//| lot <= 0.10, daily loss cap, max trades, 2 losses -> setup off,  |
//| spread cap, high-impact USD news pause (live only).              |
//| NOT validated by the acceptance criteria. Experiment only.       |
//+------------------------------------------------------------------+
#property strict
#property version "0.31"
#include <Trade\Trade.mqh>

input int    InpOnly         = 0;     // tester: 1..5 = run only this setup, 0 = use switches
input bool   InpUseSweep     = true;
input bool   InpUseLondon    = true;
input bool   InpUseNY        = true;
input bool   InpUseCRT       = true;
input bool   InpUsePDHL      = true;
input int    InpBias         = 1;     // 1 = setups 2..5 trade only with the M15 EMA50/200 trend
input double InpRiskUsd      = 25.0;
input double InpMinLot       = 0.01;
input double InpMaxLot       = 0.10;
input double InpSmallRisk    = 10.0;  // setups 1,2,4 lost on real ticks: small test size only (0 = full size)
input double InpSmallMaxLot  = 0.02;
input double InpTakeUsd      = 20.0;  // full-size trades; small trades use a proportional target. 0 = off
input bool   InpBreakeven    = true;
input double InpDailyLossPct = 3.0;
input int    InpMaxTrades    = 10;
input int    InpMaxSetupLoss = 2;     // losses per setup per day, 0 = off
input double InpRR           = 2.0;   // target for setups 2,3,5 (setup 1 uses 3R)
input int    InpMaxBars      = 36;    // time exit in M5 bars
input int    InpStartHour    = 3;
input int    InpEndHour      = 21;
input int    InpMaxSpreadPts = 40;
input int    InpNewsMin      = 30;    // live: no entries this many minutes around high-impact USD news
input long   InpMagic        = 2026200;

CTrade   g_tr;
int      hA5, hA15, hE50, hE200;
datetime g_last5 = 0, g_last15 = 0;
bool     g_tester;
string   g_log = "TAI_scalp_journal.csv";
string   g_names[6] = {"", "SWEEP", "LONDON", "NY", "CRT", "PDHL"};

void J(const string ev, const string s)
  {
   if(g_tester) return;
   int h = FileOpen(g_log, FILE_READ | FILE_WRITE | FILE_ANSI | FILE_TXT | FILE_COMMON | FILE_SHARE_READ);
   if(h == INVALID_HANDLE) return;
   FileSeek(h, 0, SEEK_END);
   FileWriteString(h, StringFormat("%s;%s;%.2f;%.2f;%s\n", TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS), ev,
                   AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY), s));
   FileClose(h);
  }

int OnInit()
  {
   g_tester = (bool)MQLInfoInteger(MQL_TESTER);
   if(!g_tester && AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO) { Print("DEMO only"); return(INIT_FAILED); }
   if(_Symbol != "XAUUSD") { Print("XAUUSD only"); return(INIT_FAILED); }
   if(InpMaxLot > 0.10 || InpMinLot > InpMaxLot || InpRiskUsd > 25.0 || InpSmallRisk > InpRiskUsd) { Print("lot cap 0.10, risk cap 25 USD"); return(INIT_FAILED); }
   g_tr.SetDeviationInPoints(30);
   hA5   = iATR(_Symbol, PERIOD_M5, 14);
   hA15  = iATR(_Symbol, PERIOD_M15, 14);
   hE50  = iMA(_Symbol, PERIOD_M15, 50, 0, MODE_EMA, PRICE_CLOSE);
   hE200 = iMA(_Symbol, PERIOD_M15, 200, 0, MODE_EMA, PRICE_CLOSE);
   if(!g_tester)
     {
      ChartSetInteger(0, CHART_SHOW_TRADE_HISTORY, true);
      ChartSetInteger(0, CHART_SHOW_TRADE_LEVELS, true);
      ChartSetInteger(0, CHART_AUTOSCROLL, true);
      ChartSetInteger(0, CHART_SHIFT, true);
      J("INIT", StringFormat("MULTI v0.31 sweep=%d london=%d ny=%d crt=%d pdhl=%d bias=%d lot=%.2f-%.2f risk=%.0f take=%.0f be=%d maxTrades=%d dailyLoss=%.1f%%",
        InpUseSweep, InpUseLondon, InpUseNY, InpUseCRT, InpUsePDHL, InpBias, InpMinLot, InpMaxLot, InpRiskUsd, InpTakeUsd, InpBreakeven, InpMaxTrades, InpDailyLossPct));
      EventSetTimer(5);
      Panel();
     }
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason) { if(!g_tester) { EventKillTimer(); Comment(""); } }
void OnTimer() { Panel(); }

bool On(const int s)
  {
   if(InpOnly > 0) return(InpOnly == s);
   return(s == 1 ? InpUseSweep : s == 2 ? InpUseLondon : s == 3 ? InpUseNY : s == 4 ? InpUseCRT : InpUsePDHL);
  }

bool Small(const int s) { return(InpSmallRisk > 0 && (s == 1 || s == 2 || s == 4)); }

double Buf(const int h, const int shift) { double b[]; return(CopyBuffer(h, 0, shift, 1, b) == 1 ? b[0] : 0); }

int Bias()
  {
   double e50 = Buf(hE50, 1), e200 = Buf(hE200, 1), c = iClose(_Symbol, PERIOD_M15, 1);
   if(e50 <= 0 || e200 <= 0) return(0);
   return((e50 > e200 && c > e50) ? 1 : (e50 < e200 && c < e50) ? -1 : 0);
  }

bool Mine(const long m) { return(m >= InpMagic && m <= InpMagic + 5); }

bool OwnPosition(ulong &ticket)
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t && Mine(PositionGetInteger(POSITION_MAGIC)) && PositionGetString(POSITION_SYMBOL) == _Symbol) { ticket = t; return(true); }
     }
   return(false);
  }

// today's closed result, entries, wins, and losses per setup
void Today(int &n, double &pnl, int &wins, int &losses[])
  {
   n = 0; pnl = 0; wins = 0; ArrayResize(losses, 6); ArrayInitialize(losses, 0);
   datetime d0 = TimeCurrent() - TimeCurrent() % 86400;
   if(!HistorySelect(d0, TimeCurrent() + 60)) return;
   for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
     {
      ulong t = HistoryDealGetTicket(i);
      long m = HistoryDealGetInteger(t, DEAL_MAGIC);
      if(!Mine(m)) continue;
      double p = HistoryDealGetDouble(t, DEAL_PROFIT) + HistoryDealGetDouble(t, DEAL_SWAP) + HistoryDealGetDouble(t, DEAL_COMMISSION);
      pnl += p;
      if(HistoryDealGetInteger(t, DEAL_ENTRY) == DEAL_ENTRY_IN) n++;
      else { if(p > 0) wins++; else if(p < 0) losses[(int)(m - InpMagic)]++; }
     }
  }

bool NewsNear()
  {
   if(g_tester || InpNewsMin <= 0) return(false);
   MqlCalendarValue v[];
   datetime now = TimeTradeServer();
   if(CalendarValueHistory(v, now - InpNewsMin * 60, now + InpNewsMin * 60, NULL, "USD") <= 0) return(false);
   for(int i = 0; i < ArraySize(v); i++)
     {
      MqlCalendarEvent e;
      if(CalendarEventById(v[i].event_id, e) && e.importance == CALENDAR_IMPORTANCE_HIGH) return(true);
     }
   return(false);
  }

void Line(const string name, const double price, const color c, const string text)
  {
   if(price <= 0) return;
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
   ObjectSetDouble(0, name, OBJPROP_PRICE, price);
   ObjectSetInteger(0, name, OBJPROP_COLOR, c);
   ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DASH);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
  }

void Panel()
  {
   if(g_tester) return;
   int n, w, l[]; double pnl; Today(n, pnl, w, l);
   int ls = 0; for(int i = 0; i < 6; i++) ls += l[i];
   ulong t; string pos = "ochiq savdo yo'q";
   if(OwnPosition(t) && PositionSelectByTicket(t))
      pos = StringFormat("%s %.2f lot @ %.2f  SL %.2f  TP %.2f  foyda %+.2f $", PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? "BUY" : "SELL",
                         PositionGetDouble(POSITION_VOLUME), PositionGetDouble(POSITION_PRICE_OPEN), PositionGetDouble(POSITION_SL),
                         PositionGetDouble(POSITION_TP), PositionGetDouble(POSITION_PROFIT));
   Line("TAI_PDH", iHigh(_Symbol, PERIOD_D1, 1), clrOrange, "Kechagi cho'qqi");
   Line("TAI_PDL", iLow(_Symbol, PERIOD_D1, 1), clrDeepSkyBlue, "Kechagi tub");
   int b = Bias();
   Comment(StringFormat("TAI XAU ROBOT v0.31  (DEMO)\nBalans %.2f $   Equity %.2f $\nBugun: %d savdo, %d yutuq, %d zarar, natija %+.2f $\nTrend M15: %s   Yangilik pauzasi: %s\nHozir: %s",
           AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY), n, w, ls, pnl,
           b > 0 ? "YUQORIGA" : b < 0 ? "PASTGA" : "aniq emas", NewsNear() ? "HA" : "yo'q", pos));
  }

void Shot(const string tag)
  {
   if(g_tester) return;
   string f = "TAI_analyst\\" + tag + "_" + IntegerToString((long)TimeCurrent()) + ".png";
   ChartRedraw(0);
   ChartScreenShot(0, f, 1600, 900, ALIGN_RIGHT);
  }

void Manage(const ulong t)
  {
   if(!PositionSelectByTicket(t)) return;
   long type = PositionGetInteger(POSITION_TYPE), mg = PositionGetInteger(POSITION_MAGIC);
   double open = PositionGetDouble(POSITION_PRICE_OPEN), sl = PositionGetDouble(POSITION_SL), tp = PositionGetDouble(POSITION_TP);
   double prof = PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
   g_tr.SetExpertMagicNumber(mg);
   double take = Small((int)(mg - InpMagic)) ? InpTakeUsd * InpSmallRisk / InpRiskUsd : InpTakeUsd;
   if(InpTakeUsd > 0 && prof >= take)
     {
      if(g_tr.PositionClose(t)) J("TAKE_USD", StringFormat("ticket=%I64u profit=%.2f", t, prof));
      return;
     }
   double risk = MathAbs(open - sl);
   bool buy = (type == POSITION_TYPE_BUY);
   double px = buy ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   bool lossSide = buy ? (sl < open) : (sl > open);
   if(InpBreakeven && lossSide && risk > 0 && (buy ? px - open : open - px) >= risk)
     {
      double be = NormalizeDouble(buy ? open + 0.10 : open - 0.10, _Digits);
      if(g_tr.PositionModify(t, be, tp)) J("BREAKEVEN", StringFormat("ticket=%I64u sl->%.2f", t, be));
     }
   if(TimeCurrent() - (datetime)PositionGetInteger(POSITION_TIME) >= InpMaxBars * 300)
      if(g_tr.PositionClose(t)) J("TIME_EXIT", StringFormat("ticket=%I64u profit=%.2f", t, prof));
  }

// tp = 0 -> rr * risk
bool Enter(const int s, const int dir, double sl, double tp, const double rr, const int &losses[])
  {
   if(InpMaxSetupLoss > 0 && losses[s] >= InpMaxSetupLoss) { J("SKIP_2LOSS", g_names[s]); return(false); }
   if(NewsNear()) { J("SKIP_NEWS", g_names[s]); return(false); }
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK), bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double e = dir > 0 ? ask : bid, dist = dir > 0 ? e - sl : sl - e;
   if(dist < 0) return(false);
   if(dist < 1.5) { dist = 1.5; sl = dir > 0 ? e - dist : e + dist; }
   if(tp == 0) tp = e + dir * rr * dist;
   if((tp - e) * dir < 0.8 * dist) { J("SKIP_RR", StringFormat("%s dir=%d", g_names[s], dir)); return(false); }
   double ct = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE);
   double unit = ct * (dist + (ask - bid));
   double lots = MathMin(Small(s) ? InpSmallMaxLot : InpMaxLot, MathFloor((Small(s) ? InpSmallRisk : InpRiskUsd) / unit * 100.0 + 1e-9) / 100.0);
   if(lots < InpMinLot) { J("SKIP_RISK", StringFormat("%s dist=%.2f", g_names[s], dist)); return(false); }
   sl = NormalizeDouble(sl, _Digits); tp = NormalizeDouble(tp, _Digits);
   g_tr.SetExpertMagicNumber(InpMagic + s);
   bool ok = dir > 0 ? g_tr.Buy(lots, _Symbol, 0, sl, tp, "TAI " + g_names[s]) : g_tr.Sell(lots, _Symbol, 0, sl, tp, "TAI " + g_names[s]);
   J(ok ? "ENTRY" : "ENTRY_FAILED", StringFormat("%s %s lots=%.2f entry=%.2f sl=%.2f tp=%.2f risk=%.2fUSD retcode=%u", g_names[s], dir > 0 ? "BUY" : "SELL",
     lots, g_tr.ResultPrice(), sl, tp, lots * unit, g_tr.ResultRetcode()));
   return(ok);
  }

int SigSweep(double &sl)
  {
   MqlRates r[]; ArraySetAsSeries(r, true);
   if(CopyRates(_Symbol, PERIOD_M5, 1, 7, r) != 7) return(0);
   double hh = r[1].high, ll = r[1].low, atr = Buf(hA5, 1);
   for(int i = 2; i <= 6; i++) { hh = MathMax(hh, r[i].high); ll = MathMin(ll, r[i].low); }
   MqlRates b = r[0]; double rng = b.high - b.low;
   if(atr <= 0 || rng < 0.8 * atr) return(0);
   if(b.high > hh && b.close < hh && b.close < b.open && b.high - MathMax(b.open, b.close) >= 0.4 * rng) { sl = b.high + 0.25 * atr; return(-1); }
   if(b.low < ll && b.close > ll && b.close > b.open && MathMin(b.open, b.close) - b.low >= 0.4 * rng) { sl = b.low - 0.25 * atr; return(1); }
   return(0);
  }

// first 15 minutes of the session: M5 close outside, then a retest of the line that holds. Stateless: rescans the session bars.
int SigORB(const int hour, const int minute, double &sl)
  {
   datetime open = TimeCurrent() - TimeCurrent() % 86400 + hour * 3600 + minute * 60;
   datetime lastClosed = iTime(_Symbol, PERIOD_M5, 1);
   if(lastClosed < open + 1200 || lastClosed > open + 3 * 3600) return(0);
   MqlRates r[]; ArraySetAsSeries(r, false);
   int n = CopyRates(_Symbol, PERIOD_M5, open, lastClosed, r);
   if(n < 5 || r[0].time != open || r[2].time != open + 600) return(0);
   double hi = MathMax(r[0].high, MathMax(r[1].high, r[2].high)), lo = MathMin(r[0].low, MathMin(r[1].low, r[2].low));
   double atr = Buf(hA5, 1); int brk = 0;
   for(int i = 3; i < n; i++)
     {
      int sig = 0;
      if(brk > 0 && r[i].low <= hi + 0.1 * atr && r[i].close > hi) sig = 1;
      if(brk < 0 && r[i].high >= lo - 0.1 * atr && r[i].close < lo) sig = -1;
      if(sig != 0)
        {
         if(i != n - 1) return(0);              // the first retest was earlier: one trade per session
         sl = (hi + lo) / 2.0;                  // middle of the range
         return(sig);
        }
      if(r[i].close > hi) brk = 1; else if(r[i].close < lo) brk = -1; else brk = 0;
     }
   return(0);
  }

int SigCRT(double &sl, double &tp)
  {
   MqlRates r[]; ArraySetAsSeries(r, true);
   if(CopyRates(_Symbol, PERIOD_M15, 1, 2, r) != 2) return(0);
   double atr = Buf(hA15, 1);
   if(atr <= 0 || r[1].high - r[1].low < 1.0 * atr) return(0);
   bool up = r[0].high > r[1].high, dn = r[0].low < r[1].low, in = r[0].close < r[1].high && r[0].close > r[1].low;
   if(!in || up == dn) return(0);
   if(dn) { sl = r[0].low - 0.1 * atr; tp = r[1].high; return(1); }
   sl = r[0].high + 0.1 * atr; tp = r[1].low; return(-1);
  }

int SigPDHL(double &sl)
  {
   double ph = iHigh(_Symbol, PERIOD_D1, 1), pl = iLow(_Symbol, PERIOD_D1, 1), atr = Buf(hA15, 1);
   MqlRates b[]; if(CopyRates(_Symbol, PERIOD_M15, 1, 1, b) != 1 || atr <= 0 || ph <= 0) return(0);
   if(b[0].high > ph && b[0].close < ph && b[0].open < ph) { sl = b[0].high + 0.1 * atr; return(-1); }
   if(b[0].low < pl && b[0].close > pl && b[0].open > pl) { sl = b[0].low - 0.1 * atr; return(1); }
   return(0);
  }

void OnTick()
  {
   ulong t = 0;
   bool has = OwnPosition(t);
   if(has) Manage(t);
   datetime b5 = iTime(_Symbol, PERIOD_M5, 0);
   if(b5 == g_last5) return;
   bool first = (g_last5 == 0);
   g_last5 = b5;
   datetime b15 = iTime(_Symbol, PERIOD_M15, 0);
   bool new15 = (b15 != g_last15); g_last15 = b15;
   if(has || first) return;                     // after a restart wait for the next bar, never act on an old one

   MqlDateTime dt; TimeToStruct(TimeCurrent(), dt);
   if(dt.hour < InpStartHour || dt.hour >= InpEndHour) return;
   if(SymbolInfoInteger(_Symbol, SYMBOL_SPREAD) > InpMaxSpreadPts) return;
   int n, w, losses[]; double pnl; Today(n, pnl, w, losses);
   if(n >= InpMaxTrades || pnl <= -InpDailyLossPct / 100.0 * AccountInfoDouble(ACCOUNT_BALANCE)) return;

   int bias = Bias();
   for(int s = 5; s >= 1; s--)                  // higher-timeframe setups first
     {
      if(!On(s)) continue;
      double sl = 0, tp = 0, rr = InpRR; int d = 0;
      if(s == 1) { d = SigSweep(sl); rr = 3.0; }
      if(s == 2) d = SigORB(10, 0, sl);
      if(s == 3) d = SigORB(16, 30, sl);
      if(s == 4 && new15) d = SigCRT(sl, tp);
      if(s == 5 && new15) d = SigPDHL(sl);
      if(d == 0) continue;
      if((s == 1 || InpBias == 1) && d != bias) { J("SKIP_BIAS", StringFormat("%s dir=%d bias=%d", g_names[s], d, bias)); continue; }
      if(Enter(s, d, sl, tp, rr, losses)) return;
     }
  }

void OnTradeTransaction(const MqlTradeTransaction &tx, const MqlTradeRequest &rq, const MqlTradeResult &rs)
  {
   if(g_tester || tx.type != TRADE_TRANSACTION_DEAL_ADD) return;
   if(!HistoryDealSelect(tx.deal) || !Mine(HistoryDealGetInteger(tx.deal, DEAL_MAGIC))) return;
   bool out = HistoryDealGetInteger(tx.deal, DEAL_ENTRY) == DEAL_ENTRY_OUT;
   if(out) J("EXIT", StringFormat("%s price=%.2f profit=%.2f", g_names[(int)(HistoryDealGetInteger(tx.deal, DEAL_MAGIC) - InpMagic)],
                     HistoryDealGetDouble(tx.deal, DEAL_PRICE), HistoryDealGetDouble(tx.deal, DEAL_PROFIT)));
   Panel(); Shot(out ? "exit" : "entry");
  }
