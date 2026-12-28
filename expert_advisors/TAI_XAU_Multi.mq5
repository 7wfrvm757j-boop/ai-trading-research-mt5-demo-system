//+------------------------------------------------------------------+
//| TAI_XAU_Multi.mq5 - EXPERIMENTAL multi-setup XAUUSD demo robot   |
//| Attach to XAUUSD M5. One position at a time. Setups:             |
//|  1 SWEEP  M5 sweep of the last N bars + rejection (from M5_Sweep)|
//|  2 LONDON first 15 min range of 10:00 server: break, retest      |
//|  3 NY     same rule for 16:30 server                             |
//|  4 CRT    M15 candle range theory: sweep of candle 1 by candle 2,|
//|           close back inside, target = other end of candle 1      |
//|  5 PDHL   M15 sweep of previous day high/low, close back inside  |
//|  6 IMPULSE strong M5 close beyond the last 12 bars, M15 trend side|
//| Guards: DEMO + XAUUSD only, SL always, lot sized to InpRiskUsd,  |
//| lot <= 0.10, daily loss cap, max trades, 2 losses -> setup off,  |
//| spread cap, high-impact USD news pause (live only).              |
//| NOT validated by the acceptance criteria. Experiment only.       |
//+------------------------------------------------------------------+
#property strict
#property version "0.55"
#include <Trade\Trade.mqh>

input int    InpOnly         = 0;     // tester: 1..6 = run only this setup, 0 = use switches
input bool   InpUseSweep     = true;
input bool   InpUseLondon    = true;
input bool   InpUseNY        = true;
input bool   InpUseCRT       = true;
input bool   InpUsePDHL      = true;
input bool   InpUseImpulse   = false; // setup 6, see backtests/mt5
input double InpImpAtr       = 1.8;   // impulse bar range in M5 ATR
input double InpImpStop      = 1.0;   // stop distance as a share of the impulse bar
input bool   InpImpSmall     = true;  // small test size for setup 6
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
input double InpGoalUsd      = 0;     // live: analyst orders (magic 2026103..2026109) close together at this profit, 0 = off
input double InpGoalStop     = 15;    // stop for the day once their closed result is at or below minus this
input string InpGoalEnd      = "";    // server time "yyyy.mm.dd hh:mi": close and delete all of them, no effect on later days

CTrade   g_tr;
int      hA5, hA15, hE50, hE200;
int      g_h150, g_h1200, g_m550, g_m5200;   // chart analysis only
datetime g_last5 = 0, g_last15 = 0;
string   g_ev = "";
bool     g_tester;
string   g_log = "TAI_scalp_journal.csv";
string   g_names[7] = {"", "SWEEP", "LONDON", "NY", "CRT", "PDHL", "IMPULS"};

void J(const string ev, const string s)
  {
   if(g_tester) return;
   if(StringFind(ev, "SKIP") == 0 || ev == "ENTRY_FAILED")
     {
      string why = ev == "SKIP_BIAS" ? "trendga qarshi, kirmadi" : ev == "SKIP_NEWS" ? "yangilik, kirmadi" : ev == "SKIP_2LOSS" ? "2 zarardan keyin o'chiq" :
                   ev == "SKIP_RR" ? "foyda/risk kichik, kirmadi" : ev == "SKIP_RISK" ? "risk katta, kirmadi" : "broker rad etdi";
      g_ev = TimeToString(TimeGMT() + 5 * 3600, TIME_MINUTES) + " " + StringSubstr(s, 0, StringFind(s + " ", " ")) + ": " + why;
     }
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
      g_h150  = iMA(_Symbol, PERIOD_H1, 50, 0, MODE_EMA, PRICE_CLOSE); g_h1200 = iMA(_Symbol, PERIOD_H1, 200, 0, MODE_EMA, PRICE_CLOSE);
      g_m550  = iMA(_Symbol, PERIOD_M5, 50, 0, MODE_EMA, PRICE_CLOSE); g_m5200 = iMA(_Symbol, PERIOD_M5, 200, 0, MODE_EMA, PRICE_CLOSE);
      Comment(""); ObjectsDeleteAll(0, "TAI_"); Style();
      J("INIT", StringFormat("MULTI v0.55 sweep=%d london=%d ny=%d crt=%d pdhl=%d impulse=%d bias=%d lot=%.2f-%.2f risk=%.0f take=%.0f be=%d maxTrades=%d dailyLoss=%.1f%% goal=%.0f until=%s",
        InpUseSweep, InpUseLondon, InpUseNY, InpUseCRT, InpUsePDHL, InpUseImpulse, InpBias, InpMinLot, InpMaxLot, InpRiskUsd, InpTakeUsd, InpBreakeven, InpMaxTrades, InpDailyLossPct, InpGoalUsd, InpGoalEnd));
      EventSetTimer(2);
      Panel();
     }
   return(INIT_SUCCEEDED);
  }

bool GoalMine(const long m) { return(m >= 2026103 && m <= 2026109); }

// Analyst orders only: take the day's goal, stop after a loss, finish at the end time.
void Goal(string &line)
  {
   line = "";
   datetime end = StringToTime(InpGoalEnd), d0 = end - end % 86400;
   if(g_tester || InpGoalUsd <= 0 || InpGoalEnd == "" || TimeCurrent() < d0 || TimeCurrent() >= d0 + 86400) return;
   double done = 0, open = 0; int np = 0, no = 0;
   if(!HistorySelect(d0, TimeCurrent() + 60)) return;
   for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
     {
      ulong t = HistoryDealGetTicket(i);
      if(GoalMine(HistoryDealGetInteger(t, DEAL_MAGIC))) done += HistoryDealGetDouble(t, DEAL_PROFIT) + HistoryDealGetDouble(t, DEAL_SWAP) + HistoryDealGetDouble(t, DEAL_COMMISSION);
     }
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong t = PositionGetTicket(i);
      if(t && GoalMine(PositionGetInteger(POSITION_MAGIC)) && PositionGetString(POSITION_SYMBOL) == _Symbol) { np++; open += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP); }
     }
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     { ulong o = OrderGetTicket(i); if(o && GoalMine(OrderGetInteger(ORDER_MAGIC)) && OrderGetString(ORDER_SYMBOL) == _Symbol) no++; }
   bool hit = done + open >= InpGoalUsd, late = TimeCurrent() >= end, lost = done <= -InpGoalStop;
   line = StringFormat("Bugungi maqsad +%.0f $: yopilgan %+.2f, ochiq %+.2f, kutuvchi %d", InpGoalUsd, done, open, no);
   if(hit) line += "  BAJARILDI"; else if(lost) line += "  TO'XTATILDI"; else if(late) line += "  VAQT TUGADI";
   if(hit || late)
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong t = PositionGetTicket(i);
         if(t && GoalMine(PositionGetInteger(POSITION_MAGIC)) && PositionGetString(POSITION_SYMBOL) == _Symbol)
            J(g_tr.PositionClose(t) ? "GOAL_CLOSE" : "GOAL_CLOSE_FAILED", StringFormat("ticket=%I64u closed=%.2f open=%.2f %s", t, done, open, hit ? "goal" : "time"));
        }
   if(hit || late || lost)
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         ulong o = OrderGetTicket(i);
         if(o && GoalMine(OrderGetInteger(ORDER_MAGIC)) && OrderGetString(ORDER_SYMBOL) == _Symbol)
            J(g_tr.OrderDelete(o) ? "GOAL_DELETE" : "GOAL_DELETE_FAILED", StringFormat("order=%I64u closed=%.2f %s", o, done, hit ? "goal" : lost ? "loss" : "time"));
        }
  }

void OnDeinit(const int reason) { if(!g_tester) { EventKillTimer(); ObjectsDeleteAll(0, "TAIV_"); ObjectsDeleteAll(0, "TAIP_"); ObjectsDeleteAll(0, "TAIT_"); } }
void OnTimer()
  {
   string gl; Goal(gl);
   static datetime drawn = 0; static int tries = 0;
   datetime b = iTime(_Symbol, PERIOD_M5, 0);
   if(b != drawn || tries < 5) { DrawAnalysis(); if(b != drawn) tries = 0; else tries++; drawn = b; }   // a few redraws while history loads
   Panel();
   if(gl != "") { PLine(12, gl, C'255,200,90'); ChartRedraw(0); }
   static datetime shot = 0;
   if(b != shot && tries >= 3) { shot = b; ChartScreenShot(0, "TAI_analyst\\live.png", 1840, 900, ALIGN_RIGHT); }   // latest view, overwritten every bar
  }

bool On(const int s)
  {
   if(InpOnly > 0) return(InpOnly == s);
   return(s == 1 ? InpUseSweep : s == 2 ? InpUseLondon : s == 3 ? InpUseNY : s == 4 ? InpUseCRT : s == 5 ? InpUsePDHL : InpUseImpulse);
  }

bool Small(const int s) { return(InpSmallRisk > 0 && (s == 1 || s == 2 || s == 4 || (s == 6 && InpImpSmall))); }

// high/low of the last real trading day: holiday stubs (range under 30% of the 10-day average) are skipped
bool PrevDay(double &ph, double &pl)
  {
   MqlRates d[]; ArraySetAsSeries(d, true);
   int n = CopyRates(_Symbol, PERIOD_D1, 1, 10, d);
   if(n < 3) return(false);
   double avg = 0; for(int i = 0; i < n; i++) avg += (d[i].high - d[i].low) / n;
   for(int i = 0; i < n; i++)
      if(d[i].high - d[i].low >= 0.3 * avg) { ph = d[i].high; pl = d[i].low; return(true); }
   return(false);
  }

double Buf(const int h, const int shift) { double b[]; return(CopyBuffer(h, 0, shift, 1, b) == 1 ? b[0] : 0); }

int Bias()
  {
   double e50 = Buf(hE50, 1), e200 = Buf(hE200, 1), c = iClose(_Symbol, PERIOD_M15, 1);
   if(e50 <= 0 || e200 <= 0) return(0);
   return((e50 > e200 && c > e50) ? 1 : (e50 < e200 && c < e50) ? -1 : 0);
  }

bool Mine(const long m) { return(m >= InpMagic && m <= InpMagic + 6); }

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
   n = 0; pnl = 0; wins = 0; ArrayResize(losses, 7); ArrayInitialize(losses, 0);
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

//==================== LIVE ANALYSIS ON THE CHART (never used for trading decisions) ====================
#define VK 3
struct Piv { int i; double p; int t; string l; };
struct Plan { string name; int dir; double level; string note; };

void VObj(const string n, const color c, const bool back)
  {
   ObjectSetInteger(0, n, OBJPROP_COLOR, c); ObjectSetInteger(0, n, OBJPROP_BACK, back);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false); ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
  }
void VRect(const string n, datetime t1, double p1, datetime t2, double p2, color c)
  { ObjectCreate(0, n, OBJ_RECTANGLE, 0, t1, p1, t2, p2); ObjectSetInteger(0, n, OBJPROP_FILL, true); VObj(n, c, true); }
void VSeg(const string n, datetime t1, double p1, datetime t2, double p2, color c, int style = STYLE_SOLID, int w = 1, bool ray = false, int type = OBJ_TREND)
  {
   ObjectCreate(0, n, (ENUM_OBJECT)type, 0, t1, p1, t2, p2); VObj(n, c, false);
   ObjectSetInteger(0, n, OBJPROP_STYLE, style); ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   if(type == OBJ_TREND) ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, ray);
  }
void VTxt(const string n, datetime t, double p, const string s, color c, int size = 8, int anchor = ANCHOR_LEFT)
  {
   ObjectCreate(0, n, OBJ_TEXT, 0, t, p); ObjectSetString(0, n, OBJPROP_TEXT, s); ObjectSetString(0, n, OBJPROP_FONT, "Segoe UI Semibold");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, size); ObjectSetInteger(0, n, OBJPROP_ANCHOR, anchor); VObj(n, c, false);
  }

int Pivots(const MqlRates &r[], const int n, Piv &pv[])
  {
   int m = 0; ArrayResize(pv, 0, 64);
   for(int i = VK; i < n - VK; i++)
      for(int t = 1; t >= -1; t -= 2)
        {
         double p = t > 0 ? r[i].high : r[i].low; bool ok = true;
         for(int k = 1; k <= VK && ok; k++)
            ok = t > 0 ? (p > r[i - k].high && p >= r[i + k].high) : (p < r[i - k].low && p <= r[i + k].low);
         if(!ok) continue;
         if(m > 0 && pv[m - 1].t == t) { if((p - pv[m - 1].p) * t > 0) { pv[m - 1].i = i; pv[m - 1].p = p; } continue; }
         ArrayResize(pv, m + 1, 64); pv[m].i = i; pv[m].p = p; pv[m].t = t; pv[m].l = ""; m++;
        }
   for(int j = 2; j < m; j++) pv[j].l = pv[j].t > 0 ? (pv[j].p > pv[j - 2].p ? "HH" : "LH") : (pv[j].p > pv[j - 2].p ? "HL" : "LL");
   return(m);
  }

string TrendWord(const int h50, const int h200, const ENUM_TIMEFRAMES tf)
  {
   double a = Buf(h50, 1), b = Buf(h200, 1), c = iClose(_Symbol, tf, 1);
   if(a <= 0 || b <= 0) return("?");
   return(a > b && c > a ? "YUQORI" : a < b && c < a ? "PAST" : "aralash");
  }

string LocalTime(const datetime server) { return(TimeToString(server - TimeTradeServer() + TimeGMT() + 5 * 3600 + 30, TIME_MINUTES)); }

// 0 not started, 1 measuring, 2 waiting for a break, 3 broke up, 4 broke down, 5 retest already happened, 6 over
int OrbState(const int hour, const int minute, double &hi, double &lo, datetime &open)
  {
   open = TimeCurrent() - TimeCurrent() % 86400 + hour * 3600 + minute * 60;
   if(TimeCurrent() < open) return(0);
   if(TimeCurrent() < open + 900) return(1);
   if(TimeCurrent() > open + 3 * 3600 + 300) return(6);
   MqlRates r[]; ArraySetAsSeries(r, false);
   int n = CopyRates(_Symbol, PERIOD_M5, open, iTime(_Symbol, PERIOD_M5, 1), r);
   if(n < 3 || r[0].time != open) return(6);
   hi = MathMax(r[0].high, MathMax(r[1].high, r[2].high)); lo = MathMin(r[0].low, MathMin(r[1].low, r[2].low));
   double atr = Buf(hA5, 1); int brk = 0;
   for(int i = 3; i < n; i++)
     {
      if(brk > 0 && r[i].low <= hi + 0.1 * atr && r[i].close > hi) return(5);
      if(brk < 0 && r[i].high >= lo - 0.1 * atr && r[i].close < lo) return(5);
      brk = r[i].close > hi ? 1 : r[i].close < lo ? -1 : 0;
     }
   return(brk > 0 ? 3 : brk < 0 ? 4 : 2);
  }

void AddPlan(Plan &p[], const string name, const int dir, const double level, const string note)
  { int m = ArraySize(p); ArrayResize(p, m + 1); p[m].name = name; p[m].dir = dir; p[m].level = level; p[m].note = note; }

// the prices the robot's own rules are waiting for right now
void Plans(Plan &p[])
  {
   ArrayResize(p, 0);
   int bias = Bias();
   MqlRates r[]; ArraySetAsSeries(r, true);
   if(InpUseSweep && bias != 0 && CopyRates(_Symbol, PERIOD_M5, 1, 6, r) == 6)
     {
      double hh = r[0].high, ll = r[0].low;
      for(int i = 1; i < 6; i++) { hh = MathMax(hh, r[i].high); ll = MathMin(ll, r[i].low); }
      AddPlan(p, "SWEEP", bias, bias < 0 ? hh : ll, "M5");
     }
   if(InpUseCRT && CopyRates(_Symbol, PERIOD_M15, 1, 1, r) == 1 && r[0].high - r[0].low >= Buf(hA15, 1))
     { AddPlan(p, "CRT", -1, r[0].high, "M15"); AddPlan(p, "CRT", 1, r[0].low, "M15"); }
   double ph = 0, pl = 0, o15 = iOpen(_Symbol, PERIOD_M15, 0);
   if(InpUsePDHL && PrevDay(ph, pl))
     {
      if(o15 < ph) AddPlan(p, "KECHAGI CHO'QQI", -1, ph, "M15");   // the rule needs the bar to open on the inner side
      if(o15 > pl) AddPlan(p, "KECHAGI TUB", 1, pl, "M15");
     }
   if(InpUseImpulse && bias != 0 && CopyRates(_Symbol, PERIOD_M5, 1, 12, r) == 12)
     {
      double hh = r[0].high, ll = r[0].low;
      for(int i = 1; i < 12; i++) { hh = MathMax(hh, r[i].high); ll = MathMin(ll, r[i].low); }
      AddPlan(p, "IMPULS", bias, bias < 0 ? ll : hh, "impuls");
     }
   for(int k = 0; k < 2; k++)
     {
      if(k == 0 ? !InpUseLondon : !InpUseNY) continue;
      double hi = 0, lo = 0; datetime o; int st = OrbState(k == 0 ? 10 : 16, k == 0 ? 0 : 30, hi, lo, o);
      if(st == 3) AddPlan(p, k == 0 ? "LONDON" : "NY", 1, hi, "retest");
      if(st == 4) AddPlan(p, k == 0 ? "LONDON" : "NY", -1, lo, "retest");
     }
  }

void DrawAnalysis()
  {
   if(g_tester) return;
   ObjectsDeleteAll(0, "TAIV_");
   MqlRates r[]; ArraySetAsSeries(r, false);
   int n = CopyRates(_Symbol, PERIOD_M5, 1, 200, r);
   if(n < 50) return;
   double atr = Buf(hA5, 1); if(atr <= 0) return;
   datetime now = iTime(_Symbol, PERIOD_M5, 0), right = now + 300 * 14;
   double px = r[n - 1].close;
   color cUp = C'70,200,150', cDn = C'240,110,90', cTxt = C'190,190,190', cGold = C'255,170,70';

   // swing structure
   Piv pv[]; int m = Pivots(r, n, pv);
   for(int j = MathMax(2, m - 14); j < m; j++)
      VTxt("TAIV_p" + IntegerToString(j), r[pv[j].i].time, pv[j].p + pv[j].t * 0.25 * atr, pv[j].l, pv[j].t > 0 ? cDn : cUp, 8, pv[j].t > 0 ? ANCHOR_LOWER : ANCHOR_UPPER);

   // BOS / CHoCH and the order block behind the last breaks
   int bA[], bB[], bD[]; double bP[]; string bL[]; int nb = 0, trend = 0, iH = -1, iL = -1, q = 0;
   for(int i = 0; i < n; i++)
     {
      while(q < m && pv[q].i + VK <= i) { if(pv[q].t > 0) iH = q; else iL = q; q++; }
      int d = 0, w = -1;
      if(iH >= 0 && r[i].close > pv[iH].p) { d = 1; w = iH; iH = -1; }
      else if(iL >= 0 && r[i].close < pv[iL].p) { d = -1; w = iL; iL = -1; }
      if(d == 0) continue;
      ArrayResize(bA, nb + 1, 32); ArrayResize(bB, nb + 1, 32); ArrayResize(bD, nb + 1, 32); ArrayResize(bP, nb + 1, 32); ArrayResize(bL, nb + 1, 32);
      bA[nb] = pv[w].i; bB[nb] = i; bD[nb] = d; bP[nb] = pv[w].p; bL[nb] = (trend != 0 && trend != d) ? "CHoCH" : "BOS"; nb++;
      trend = d;
     }
   for(int b = MathMax(0, nb - 5); b < nb; b++)
     {
      string id = IntegerToString(b); color c = bD[b] > 0 ? cUp : cDn;
      VSeg("TAIV_b" + id, r[bA[b]].time, bP[b], r[bB[b]].time, bP[b], c, STYLE_DOT);
      VTxt("TAIV_bt" + id, r[(bA[b] + bB[b]) / 2].time, bP[b], bL[b], c, 8, bD[b] > 0 ? ANCHOR_LOWER : ANCHOR_UPPER);
      if(b < nb - 3) continue;
      int ob = -1;
      for(int i = bA[b]; i < bB[b]; i++)
         if((r[i].close - r[i].open) * bD[b] < 0 && (ob < 0 || (bD[b] > 0 ? r[i].low < r[ob].low : r[i].high > r[ob].high))) ob = i;
      if(ob < 0) continue;
      bool dead = false;
      for(int i = bB[b]; i < n && !dead; i++) dead = bD[b] > 0 ? r[i].close < r[ob].low : r[i].close > r[ob].high;
      if(dead) continue;
      VRect("TAIV_ob" + id, r[ob].time, r[ob].high, now, r[ob].low, bD[b] > 0 ? C'18,52,42' : C'66,30,26');
      VTxt("TAIV_obt" + id, r[ob].time, bD[b] > 0 ? r[ob].low : r[ob].high, bD[b] > 0 ? "Demand OB" : "Supply OB", c, 7, bD[b] > 0 ? ANCHOR_LEFT_UPPER : ANCHOR_LEFT_LOWER);
     }

   // unfilled fair value gaps
   int nf = 0;
   for(int i = n - 1; i >= n - 100 && i >= 2 && nf < 3; i--)
     {
      double a = 0, z = 0; int d = 0;
      if(r[i].low - r[i - 2].high >= 0.5 * atr) { d = 1; a = r[i].low; z = r[i - 2].high; }
      if(r[i - 2].low - r[i].high >= 0.5 * atr) { d = -1; a = r[i - 2].low; z = r[i].high; }
      if(d == 0) continue;
      bool filled = false;
      for(int k = i + 1; k < n && !filled; k++) filled = d > 0 ? r[k].low <= z : r[k].high >= a;
      if(filled) continue;
      VRect("TAIV_f" + IntegerToString(nf), r[i - 1].time, a, now, z, d > 0 ? C'22,40,62' : C'58,34,58');
      VTxt("TAIV_ft" + IntegerToString(nf), r[i - 1].time, (a + z) / 2, "FVG", cTxt, 7); nf++;
     }

   // trend lines through the last two swing highs and lows
   for(int t = 1; t >= -1; t -= 2)
     {
      int a = -1, b = -1;
      for(int j = m - 1; j >= 0 && a < 0; j--) if(pv[j].t == t) { if(b < 0) b = j; else a = j; }
      if(a >= 0) VSeg("TAIV_t" + IntegerToString(t), r[pv[a].i].time, pv[a].p, r[pv[b].i].time, pv[b].p, C'130,130,130', STYLE_SOLID, 1, true);
     }

   // liquidity beyond the extreme swings
   double top = 0, bot = 0; int it = 0, ib = 0;
   for(int j = 0; j < m; j++)
     { if(pv[j].t > 0 && (top == 0 || pv[j].p > top)) { top = pv[j].p; it = pv[j].i; } if(pv[j].t < 0 && (bot == 0 || pv[j].p < bot)) { bot = pv[j].p; ib = pv[j].i; } }
   if(top > px) { VSeg("TAIV_bsl", r[it].time, top, right, top, cTxt, STYLE_DASH); VTxt("TAIV_bslt", r[it].time, top, "BSL (likvidlik)", cTxt, 8, ANCHOR_LEFT_LOWER); }
   if(bot > 0 && bot < px) { VSeg("TAIV_ssl", r[ib].time, bot, right, bot, cTxt, STYLE_DASH); VTxt("TAIV_sslt", r[ib].time, bot, "SSL (likvidlik)", cTxt, 8, ANCHOR_LEFT_UPPER); }

   // volume profile of the day (tick volume)
   datetime d0 = now - now % 86400; int s0 = n; while(s0 > 0 && r[s0 - 1].time >= d0) s0--;
   if(n - s0 > 12)
     {
      double hi = r[s0].high, lo = r[s0].low, v[60], tot = 0; ArrayInitialize(v, 0);
      for(int i = s0; i < n; i++) { hi = MathMax(hi, r[i].high); lo = MathMin(lo, r[i].low); }
      double st = (hi - lo) / 60.0;
      if(st > 0)
        {
         for(int i = s0; i < n; i++)
           {
            int a = (int)MathMin(59, (r[i].low - lo) / st), z = (int)MathMin(59, (r[i].high - lo) / st);
            for(int k = a; k <= z; k++) v[k] += (double)r[i].tick_volume / (z - a + 1);
            tot += (double)r[i].tick_volume;
           }
         int pc = ArrayMaximum(v), a = pc, z = pc; double acc = v[pc];
         while(acc < 0.7 * tot && (a > 0 || z < 59))
           { double dn = a > 0 ? v[a - 1] : -1, up = z < 59 ? v[z + 1] : -1; if(up >= dn) { z++; acc += v[z]; } else { a--; acc += v[a]; } }
         double lv[3]; lv[0] = lo + (z + 1) * st; lv[1] = lo + (pc + 0.5) * st; lv[2] = lo + a * st;
         string nm[3] = {"VAH", "POC", "VAL"};
         for(int k = 0; k < 3; k++)
           {
            VSeg("TAIV_v" + nm[k], r[s0].time, lv[k], right, lv[k], k == 1 ? C'200,150,60' : C'110,95,70', k == 1 ? STYLE_SOLID : STYLE_DOT);
            VTxt("TAIV_vt" + nm[k], right, lv[k], nm[k], cGold, 8);
           }
        }
     }

   double ph = 0, pl = 0;
   if(PrevDay(ph, pl))
     {
      VSeg("TAIV_pdh", r[0].time, ph, right, ph, C'255,150,60', STYLE_DASH); VTxt("TAIV_pdht", right, ph, "Kechagi cho'qqi", C'255,150,60', 8);
      VSeg("TAIV_pdl", r[0].time, pl, right, pl, C'90,170,240', STYLE_DASH); VTxt("TAIV_pdlt", right, pl, "Kechagi tub", C'90,170,240', 8);
     }

   // session range boxes
   for(int k = 0; k < 2; k++)
     {
      double hi = 0, lo = 0; datetime o; int st = OrbState(k == 0 ? 10 : 16, k == 0 ? 0 : 30, hi, lo, o);
      if(st < 2 || st > 5) continue;
      VRect("TAIV_o" + IntegerToString(k), o, hi, now, lo, C'48,44,20');
      VTxt("TAIV_ot" + IntegerToString(k), o, hi, k == 0 ? "LONDON 15 daq" : "NY 15 daq", cGold, 8, ANCHOR_LEFT_LOWER);
     }

   // nearest price the robot waits for on each side
   Plan wp[]; Plans(wp); ulong tk;
   if(!OwnPosition(tk))
      for(int d = -1; d <= 1; d += 2)
        {
         int best = -1;
         for(int i = 0; i < ArraySize(wp); i++)
            if(wp[i].dir == d && wp[i].note != "impuls" && MathAbs(wp[i].level - px) < 12 * atr && (best < 0 || MathAbs(wp[i].level - px) < MathAbs(wp[best].level - px))) best = i;
         if(best < 0) continue;
         string id = IntegerToString(d); double lv = wp[best].level; color c = d > 0 ? cUp : cDn;
         VRect("TAIV_z" + id, now, lv, right, lv - d * 0.6 * atr, d > 0 ? C'20,80,60' : C'105,38,32');
         VTxt("TAIV_zt" + id, now + 300, lv - d * 0.3 * atr, StringFormat("%s: narx %.2f ga %s (%s)", d > 0 ? "BUY" : "SELL", lv, lv > px ? "chiqsa" : "tushsa", wp[best].name), clrWhite, 9);
         VSeg("TAIV_za" + id, now + 300 * (d > 0 ? 10 : 4), lv, now + 300 * (d > 0 ? 12 : 6), lv + d * 1.1 * atr, c, STYLE_SOLID, 2, false, OBJ_ARROWED_LINE);
        }
   // New York range not broken yet: mark both possible entries with their stop and rough target
   double nh = 0, nl = 0; datetime no;
   if(InpUseNY && !OwnPosition(tk) && OrbState(16, 30, nh, nl, no) == 2)
     {
      double mid = (nh + nl) / 2.0, rk = nh - mid;
      double lot = MathMax(InpMinLot, MathMin(InpMaxLot, MathFloor(InpRiskUsd / (rk * 100.0) * 100.0) / 100.0));
      double tg = MathMin(InpTakeUsd / (lot * 100.0), InpRR * rk);
      for(int d = -1; d <= 1; d += 2)
        {
         string id = IntegerToString(d); double lv = d > 0 ? nh : nl; color c = d > 0 ? cUp : cDn;
         VRect("TAIV_ny" + id, now + 300, lv, right, lv + d * tg, d > 0 ? C'20,80,60' : C'105,38,32');
         VSeg("TAIV_nye" + id, now, lv, right, lv, c, STYLE_SOLID, 2);
         VTxt("TAIV_nyt" + id, now + 600, lv + d * tg * 0.32, StringFormat("%s %.2f  (%.2f lot)", d > 0 ? "BUY" : "SELL", lv, lot), clrWhite, 10);
         VTxt("TAIV_nyg" + id, now + 600, lv + d * tg * 0.75, StringFormat("foyda ~%.2f da", lv + d * tg), c, 9);
        }
      VSeg("TAIV_nysl", now, mid, right, mid, C'255,90,90', STYLE_DOT);
      VTxt("TAIV_nyslt", right, mid, StringFormat("SL %.2f", mid), C'255,90,90', 8);
     }
   // pending orders at the broker: the nearest one gets stop and target boxes, the others a label
   double oh = 0, ol = 0; ulong near = 0; double nd = 0;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong o = OrderGetTicket(i);
      if(o == 0 || OrderGetString(ORDER_SYMBOL) != _Symbol) continue;
      double op = OrderGetDouble(ORDER_PRICE_OPEN);
      if(near == 0 || MathAbs(op - px) < nd) { near = o; nd = MathAbs(op - px); }
     }
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong o = OrderGetTicket(i);
      if(o == 0 || OrderGetString(ORDER_SYMBOL) != _Symbol) continue;
      double op = OrderGetDouble(ORDER_PRICE_OPEN), os = OrderGetDouble(ORDER_SL), ot = OrderGetDouble(ORDER_TP), lt = OrderGetDouble(ORDER_VOLUME_CURRENT);
      bool sell = OrderGetInteger(ORDER_TYPE) == ORDER_TYPE_SELL_LIMIT || OrderGetInteger(ORDER_TYPE) == ORDER_TYPE_SELL_STOP;
      string w = sell ? "SELL" : "BUY";
      if(o != near || os <= 0 || ot <= 0) { VTxt("TAIV_ord" + IntegerToString(i), now + 600, op + 0.3 * atr, StringFormat("KUTUVCHI %s %.2f", w, op), C'255,200,90', 9); continue; }
      oh = MathMax(os, ot); ol = MathMin(os, ot);
      VRect("TAIV_osl", now + 300, op, right, os, C'105,38,32'); VRect("TAIV_otp", now + 300, op, right, ot, C'20,80,60');
      VSeg("TAIV_oen", now - 300 * 6, op, right, op, C'255,200,90', STYLE_SOLID, 2);
      VTxt("TAIV_ot1", now + 600, op + (os - op) * 0.25, StringFormat("%s KIRISH %.2f  (%.2f lot)", w, op, lt), clrWhite, 10);
      VTxt("TAIV_ot2", now + 600, op + (os - op) * 0.75, StringFormat("SL %.2f  (-%.1f $)", os, MathAbs(os - op) * lt * 100.0), C'255,150,140', 9);
      VTxt("TAIV_ot3", now + 600, op + (ot - op) * 0.85, StringFormat("FOYDA %.2f  (+%.1f $)", ot, MathAbs(ot - op) * lt * 100.0), C'130,240,190', 9);
      VSeg("TAIV_oa1", now, px, now + 300 * 5, op, C'255,200,90', STYLE_DOT, 1, false, OBJ_ARROWED_LINE);
      VSeg("TAIV_oa2", now + 300 * 5, op, now + 300 * 12, ot, C'130,240,190', STYLE_SOLID, 2, false, OBJ_ARROWED_LINE);
     }
   // vertical range: visible candles plus today's New York entry boxes
   int vis = (int)MathMin(n, MathMax(60, ChartGetInteger(0, CHART_VISIBLE_BARS))); double vh = r[n - 1].high, vl = r[n - 1].low;
   for(int i = n - vis; i < n; i++) { vh = MathMax(vh, r[i].high); vl = MathMin(vl, r[i].low); }
   if(nh > 0) { vh = MathMax(vh, nh + 0.7 * (nh - nl)); vl = MathMin(vl, nl - 0.7 * (nh - nl)); }
   if(oh > 0) { vh = MathMax(vh, oh); vl = MathMin(vl, ol); }
   double pad = 0.04 * (vh - vl);
   ChartSetInteger(0, CHART_SCALEFIX, true); ChartSetDouble(0, CHART_FIXED_MAX, vh + pad); ChartSetDouble(0, CHART_FIXED_MIN, vl - pad);
   ObjectsDeleteAll(0, "TAIP_");                  // the panel is rebuilt on top of the drawings
  }

// the open trade: red loss box, green profit box, live result
void DrawTrade()
  {
   if(g_tester) return;
   ulong t;
   if(!OwnPosition(t) || !PositionSelectByTicket(t)) { ObjectsDeleteAll(0, "TAIT_"); return; }
   ObjectsDeleteAll(0, "TAIT_");
   bool buy = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY; int d = buy ? 1 : -1, s = (int)(PositionGetInteger(POSITION_MAGIC) - InpMagic);
   double o = PositionGetDouble(POSITION_PRICE_OPEN), sl = PositionGetDouble(POSITION_SL), tp = PositionGetDouble(POSITION_TP), lot = PositionGetDouble(POSITION_VOLUME);
   double take = Small(s) ? InpTakeUsd * InpSmallRisk / InpRiskUsd : InpTakeUsd, goal = tp;
   if(InpTakeUsd > 0 && lot > 0) { double g = o + d * take / (lot * SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE)); if((tp - g) * d > 0) goal = g; }
   datetime a = (datetime)PositionGetInteger(POSITION_TIME), z = iTime(_Symbol, PERIOD_M5, 0) + 300 * 14;
   if((o - sl) * d > 0) VRect("TAIT_l", a, o, z, sl, C'95,32,32');
   VRect("TAIT_p", a, o, z, goal, C'18,80,58');
   VSeg("TAIT_e", a, o, z, o, clrWhite, STYLE_SOLID, 1);
   VSeg("TAIT_a", a, o, z - 600, goal, C'255,170,70', STYLE_SOLID, 2, false, OBJ_ARROWED_LINE);
   VTxt("TAIT_te", a, o, StringFormat(" %s %.2f lot @ %.2f  (%s)", buy ? "BUY" : "SELL", lot, o, g_names[s]), clrWhite, 9, buy ? ANCHOR_LEFT_UPPER : ANCHOR_LEFT_LOWER);
   VTxt("TAIT_ts", a, sl, StringFormat(" SL %.2f", sl), C'255,130,120', 9, buy ? ANCHOR_LEFT_UPPER : ANCHOR_LEFT_LOWER);
   VTxt("TAIT_tg", a, goal, StringFormat(" Foydani olish %.2f", goal), C'120,230,180', 9, buy ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER);
   double pr = PositionGetDouble(POSITION_PROFIT);
   VTxt("TAIT_r", z, o, StringFormat("%+.2f $", pr), pr >= 0 ? C'120,230,180' : C'255,130,120', 14);
  }

void PLine(const int row, const string s, const color c, const int size = 9)
  {
   string n = "TAIP_" + IntegerToString(row);
   if(ObjectFind(0, n) < 0)
     {
      ObjectCreate(0, n, OBJ_LABEL, 0, 0, 0); ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_XDISTANCE, 16); ObjectSetInteger(0, n, OBJPROP_YDISTANCE, 28 + row * 21);
      ObjectSetString(0, n, OBJPROP_FONT, "Segoe UI"); VObj(n, c, false); ObjectSetInteger(0, n, OBJPROP_ZORDER, 2);
     }
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, size); ObjectSetInteger(0, n, OBJPROP_COLOR, c); ObjectSetString(0, n, OBJPROP_TEXT, s == "" ? " " : s);
  }

void Panel()
  {
   if(g_tester) return;
   if(ObjectFind(0, "TAIP_bg") < 0)
     {
      ObjectCreate(0, "TAIP_bg", OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, "TAIP_bg", OBJPROP_XDISTANCE, 8); ObjectSetInteger(0, "TAIP_bg", OBJPROP_YDISTANCE, 20);
      ObjectSetInteger(0, "TAIP_bg", OBJPROP_XSIZE, 575); ObjectSetInteger(0, "TAIP_bg", OBJPROP_YSIZE, 312);
      ObjectSetInteger(0, "TAIP_bg", OBJPROP_BGCOLOR, C'24,20,18'); ObjectSetInteger(0, "TAIP_bg", OBJPROP_BORDER_TYPE, BORDER_FLAT);
      VObj("TAIP_bg", C'120,75,35', false);
     }
   int n, w, l[]; double pnl; Today(n, pnl, w, l);
   int ls = 0; for(int i = 0; i < 7; i++) ls += l[i];
   color g = C'205,205,205', gold = C'255,170,70', gr = C'120,230,180', rd = C'255,130,120'; int row = 0;
   PLine(row++, StringFormat("TAI XAU ROBOT v0.5  DEMO   %s Toshkent", LocalTime(TimeTradeServer())), gold, 10);
   PLine(row++, StringFormat("Balans %.2f $    Equity %.2f $", AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY)), g);
   PLine(row++, StringFormat("Bugun: %d savdo, %d yutuq, %d zarar, natija %+.2f $", n, w, ls, pnl), pnl >= 0 ? gr : rd);
   PLine(row++, StringFormat("Trend:  H1 %s   M15 %s   M5 %s", TrendWord(g_h150, g_h1200, PERIOD_H1), TrendWord(hE50, hE200, PERIOD_M15), TrendWord(g_m550, g_m5200, PERIOD_M5)), g);
   ulong t; MqlDateTime dt; TimeToStruct(TimeCurrent(), dt);
   string st = "bozorni kuzatyapti"; color sc = gr;
   if(!TerminalInfoInteger(TERMINAL_CONNECTED)) { st = "INTERNET / BROKER ALOQASI YO'Q"; sc = rd; }
   else if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED)) { st = "ALGOTREYDING O'CHIQ, savdo ocha olmaydi"; sc = rd; }
   else if(Killed()) { st = "FAVQULODDA TO'XTATISH YOQILGAN, yangi savdo ochmaydi"; sc = rd; }
   else if(OwnPosition(t) && PositionSelectByTicket(t)) { st = StringFormat("SAVDO OCHIQ, hozir %+.2f $", PositionGetDouble(POSITION_PROFIT)); sc = gold; }
   else if(dt.hour < InpStartHour || dt.hour >= InpEndHour) { st = "ish vaqti tugagan, yangi savdo ochmaydi"; sc = g; }
   else if(n >= InpMaxTrades || pnl <= -InpDailyLossPct / 100.0 * AccountInfoDouble(ACCOUNT_BALANCE)) { st = "kunlik chegara, bugun yangi savdo yo'q"; sc = rd; }
   else if(NewsNear()) { st = "muhim USD yangilik, pauza"; sc = gold; }
   PLine(row++, "Holat: " + st, sc);
   PLine(row++, "ROBOT NIMANI KUTYAPTI:", gold);
   Plan p[]; Plans(p); double hi0 = iHigh(_Symbol, PERIOD_M5, 0), lo0 = iLow(_Symbol, PERIOD_M5, 0), hiq = iHigh(_Symbol, PERIOD_M15, 0), loq = iLow(_Symbol, PERIOD_M15, 0);
   for(int i = 0; i < ArraySize(p) && row < 13; i++)
     {
      bool q = p[i].note == "M15"; string s;
      if(p[i].note == "retest") s = StringFormat("%s %s: %.2f ga qaytib ushlab qolsa", p[i].name, p[i].dir > 0 ? "BUY" : "SELL", p[i].level);
      else if(p[i].note == "impuls") s = StringFormat("IMPULS %s: kuchli M5 sham %.2f dan %s yopilsa", p[i].dir > 0 ? "BUY" : "SELL", p[i].level, p[i].dir > 0 ? "tepada" : "pastda");
      else
        {
         bool hit = p[i].dir < 0 ? (q ? hiq : hi0) > p[i].level : (q ? loq : lo0) < p[i].level;
         s = hit ? StringFormat("%s %s: %.2f sindi, %s sham qaytib yopilsa kiradi", p[i].name, p[i].dir > 0 ? "BUY" : "SELL", p[i].level, p[i].note)
                 : StringFormat("%s %s: %.2f dan %s o'tib qaytsa", p[i].name, p[i].dir > 0 ? "BUY" : "SELL", p[i].level, p[i].dir > 0 ? "pastga" : "tepaga");
        }
      PLine(row++, s, p[i].dir > 0 ? gr : rd);
     }
   if(InpUseNY && row < 13)
     {
      double hi = 0, lo = 0; datetime o; int s = OrbState(16, 30, hi, lo, o);
      if(s == 0) PLine(row++, "NY: " + LocalTime(o) + " da boshlanadi", g);
      if(s == 1) PLine(row++, "NY: birinchi 15 daqiqa o'lchanyapti, " + LocalTime(o + 900) + " gacha", g);
      if(s == 2)
        {
         PLine(row++, StringFormat("NY BUY: M5 sham %.2f dan tepada yopilib, qaytib ushlasa", hi), gr);
         PLine(row++, StringFormat("NY SELL: M5 sham %.2f dan pastda yopilib, qaytib o'tolmasa", lo), rd);
        }
     }
   while(row < 13) PLine(row++, "", g);
   PLine(13, g_ev == "" ? "Oxirgi qaror: hali signal bo'lmadi" : "Oxirgi qaror: " + g_ev, C'160,160,160', 8);
   DrawTrade();
   ChartRedraw(0);
  }

void Style()
  {
   ChartSetInteger(0, CHART_COLOR_BACKGROUND, C'14,12,12'); ChartSetInteger(0, CHART_COLOR_FOREGROUND, C'150,150,150'); ChartSetInteger(0, CHART_SHOW_GRID, false);
   ChartSetInteger(0, CHART_SHOW_VOLUMES, CHART_VOLUME_HIDE); ChartSetInteger(0, CHART_MODE, CHART_CANDLES); ChartSetInteger(0, CHART_FOREGROUND, false);
   ChartSetInteger(0, CHART_COLOR_CANDLE_BULL, C'235,235,235'); ChartSetInteger(0, CHART_COLOR_CHART_UP, C'235,235,235');
   ChartSetInteger(0, CHART_COLOR_CANDLE_BEAR, C'240,120,50'); ChartSetInteger(0, CHART_COLOR_CHART_DOWN, C'240,120,50');
   ChartSetInteger(0, CHART_SCALE, 3); ChartSetInteger(0, CHART_SHIFT, true); ChartSetDouble(0, CHART_SHIFT_SIZE, 22);
   ChartSetInteger(0, CHART_AUTOSCROLL, true); ChartNavigate(0, CHART_END, 0);
  }
//==================== END OF LIVE ANALYSIS ====================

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
   double ph = 0, pl = 0, atr = Buf(hA15, 1);
   MqlRates b[]; if(!PrevDay(ph, pl) || CopyRates(_Symbol, PERIOD_M15, 1, 1, b) != 1 || atr <= 0) return(0);
   if(b[0].high > ph && b[0].close < ph && b[0].open < ph) { sl = b[0].high + 0.1 * atr; return(-1); }
   if(b[0].low < pl && b[0].close > pl && b[0].open > pl) { sl = b[0].low - 0.1 * atr; return(1); }
   return(0);
  }

int SigImpulse(double &sl)
  {
   MqlRates r[]; ArraySetAsSeries(r, true);
   double atr = Buf(hA5, 2);                     // ATR before the impulse bar
   if(atr <= 0 || CopyRates(_Symbol, PERIOD_M5, 1, 13, r) != 13) return(0);
   double hh = r[1].high, ll = r[1].low, rng = r[0].high - r[0].low, body = r[0].close - r[0].open;
   for(int i = 2; i <= 12; i++) { hh = MathMax(hh, r[i].high); ll = MathMin(ll, r[i].low); }
   if(rng < InpImpAtr * atr || MathAbs(body) < 0.6 * rng) return(0);
   int d = (body > 0 && r[0].close > hh) ? 1 : (body < 0 && r[0].close < ll) ? -1 : 0;
   if(d != 0) sl = r[0].close - d * (InpImpStop * rng + 0.1 * atr);
   return(d);
  }

// Kill switch shared with the terminal: while Common\Files\AURELIA\KILL exists no new trade opens and this project's pending orders are removed.
bool Killed() { return(!g_tester && FileIsExist("AURELIA\\KILL", FILE_COMMON)); }
void KillPending()
  {
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     { ulong k = OrderGetTicket(i); long m = OrderGetInteger(ORDER_MAGIC); if(k > 0 && OrderGetString(ORDER_SYMBOL) == _Symbol && m >= 2026100 && m < 2026400) { CTrade x; if(x.OrderDelete(k)) J("KILL", "pending order removed"); } }
  }

void OnTick()
  {
   ulong t = 0;
   bool has = OwnPosition(t);
   if(has) Manage(t);
   if(Killed()) { KillPending(); g_last5 = iTime(_Symbol, PERIOD_M5, 0); return; }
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
   for(int k = 0; k < 6; k++)                   // higher-timeframe setups first, impulse last
     {
      int s = k < 5 ? 5 - k : 6;
      if(!On(s)) continue;
      double sl = 0, tp = 0, rr = InpRR; int d = 0;
      if(s == 1) { d = SigSweep(sl); rr = 3.0; }
      if(s == 2) d = SigORB(10, 0, sl);
      if(s == 3) d = SigORB(16, 30, sl);
      if(s == 4 && new15) d = SigCRT(sl, tp);
      if(s == 5 && new15) d = SigPDHL(sl);
      if(s == 6) d = SigImpulse(sl);
      if(d == 0) continue;
      if((s == 1 || s == 6 || InpBias == 1) && d != bias) { J("SKIP_BIAS", StringFormat("%s dir=%d bias=%d", g_names[s], d, bias)); continue; }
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
   DrawAnalysis(); Panel(); Shot(out ? "exit" : "entry");
  }
