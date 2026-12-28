//+------------------------------------------------------------------+
//| TAI_Bridge.mq5 - live data bridge for the XAUUSD terminal.       |
//| Loops until removed. Writes JSON to Common\Files\AURELIA:        |
//|  live.json   quote, account, symbol spec, positions, orders      |
//|  bars_*.json M1 M5 M15 M30 H1 H4 D1                              |
//|  deals.json  closed deals of the last 60 days                    |
//|  news.json   USD calendar, medium and high impact                |
//| Commands (cmd.txt): "check" asks the broker to validate an order |
//| with OrderCheck, nothing is sent. "send" is refused unless       |
//| InpDemoExecution is true, the account is DEMO, no KILL file      |
//| exists, a stop is given and lot/risk are within the hard caps.   |
//| No account number, name or password is ever written.             |
//+------------------------------------------------------------------+
#property script_show_inputs
#property strict
#include <Trade\Trade.mqh>
input bool   InpDemoExecution = false;   // locked until the user gives separate permission
input double InpMaxLot        = 0.10;
input double InpMaxRiskUsd    = 25.0;
input int    InpBars          = 700;
input long   InpMagic         = 2026300;

string DIR = "AURELIA\\", SYM = "XAUUSD";
ENUM_TIMEFRAMES TF[7] = {PERIOD_M1, PERIOD_M5, PERIOD_M15, PERIOD_M30, PERIOD_H1, PERIOD_H4, PERIOD_D1};
string TN[7] = {"M1", "M5", "M15", "M30", "H1", "H4", "D1"};
datetime g_lastBar[7]; ulong g_lastWrite[7]; ulong g_seq = 0; int g_deals = -1; ulong g_dealsAt = 0, g_newsAt = 0; string g_cmd = "";

string N(const double v, const int d = 2) { return(DoubleToString(v, d)); }
string B(const bool v) { return(v ? "true" : "false"); }
string Esc(string s) { StringReplace(s, "\\", "/"); StringReplace(s, "\"", "'"); StringReplace(s, "\n", " "); StringReplace(s, "\r", " "); return(s); }

bool Put(const string name, const string text)
  {
   string tmp = DIR + name + ".tmp";
   int h = FileOpen(tmp, FILE_WRITE | FILE_BIN | FILE_COMMON);
   if(h == INVALID_HANDLE) return(false);
   uchar u[]; int n = StringToCharArray(text, u, 0, WHOLE_ARRAY, CP_UTF8) - 1;
   FileWriteArray(h, u, 0, n); FileClose(h);
   return(FileMove(tmp, FILE_COMMON, DIR + name, FILE_COMMON | FILE_REWRITE));
  }

string BarRow(const MqlRates &r) { return(StringFormat("[%I64d,%s,%s,%s,%s,%I64d,%d,%I64d]", (long)r.time, N(r.open), N(r.high), N(r.low), N(r.close), r.tick_volume, r.spread, r.real_volume)); }

void Bars(const int k, const bool force)
  {
   datetime b = iTime(SYM, TF[k], 0);
   ulong now = GetTickCount64();
   if(!force && b == g_lastBar[k] && now - g_lastWrite[k] < (ulong)(k < 2 ? 5000 : 20000)) return;
   MqlRates r[]; ArraySetAsSeries(r, false);
   int n = CopyRates(SYM, TF[k], 0, InpBars, r);
   if(n < 10) return;
   string s = StringFormat("{\"tf\":\"%s\",\"n\":%d,\"written\":%I64d,\"bars\":[", TN[k], n, (long)TimeGMT());
   for(int i = 0; i < n; i++) s += (i ? "," : "") + BarRow(r[i]);
   if(Put("bars_" + TN[k] + ".json", s + "]}")) { g_lastBar[k] = b; g_lastWrite[k] = now; }
  }

void Live()
  {
   MqlTick t; bool q = SymbolInfoTick(SYM, t);
   string mode = AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO ? "DEMO" : AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_REAL ? "REAL" : "CONTEST";
   datetime from, to; bool sess = false; MqlDateTime dt; datetime srv = TimeTradeServer(); TimeToStruct(srv, dt); long sec = srv % 86400;
   for(int i = 0; i < 5 && SymbolInfoSessionTrade(SYM, (ENUM_DAY_OF_WEEK)dt.day_of_week, i, from, to); i++) if(sec >= (long)from && sec < (long)to) sess = true;
   string s = StringFormat("{\"seq\":%I64u,\"gmt\":%I64d,\"server_time\":%I64d,\"build\":%d,\"connected\":%s,\"ping_ms\":%s,\"algo_allowed\":%s,\"demo_execution\":%s,", ++g_seq, (long)TimeGMT(), (long)srv,
              (int)TerminalInfoInteger(TERMINAL_BUILD), B(TerminalInfoInteger(TERMINAL_CONNECTED) != 0), N(TerminalInfoInteger(TERMINAL_PING_LAST) / 1000.0, 1), B(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) != 0), B(InpDemoExecution));
   s += StringFormat("\"tick\":{\"ok\":%s,\"bid\":%s,\"ask\":%s,\"time_msc\":%I64d,\"volume\":%I64u},", B(q), N(t.bid), N(t.ask), t.time_msc, t.volume);
   s += StringFormat("\"account\":{\"mode\":\"%s\",\"server\":\"%s\",\"currency\":\"%s\",\"leverage\":%I64d,\"balance\":%s,\"equity\":%s,\"margin\":%s,\"margin_free\":%s,\"margin_level\":%s,\"hedging\":%s},",
              mode, Esc(AccountInfoString(ACCOUNT_SERVER)), AccountInfoString(ACCOUNT_CURRENCY), AccountInfoInteger(ACCOUNT_LEVERAGE), N(AccountInfoDouble(ACCOUNT_BALANCE)), N(AccountInfoDouble(ACCOUNT_EQUITY)),
              N(AccountInfoDouble(ACCOUNT_MARGIN)), N(AccountInfoDouble(ACCOUNT_MARGIN_FREE)), N(AccountInfoDouble(ACCOUNT_MARGIN_LEVEL)), B(AccountInfoInteger(ACCOUNT_MARGIN_MODE) == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING));
   s += StringFormat("\"symbol\":{\"name\":\"%s\",\"description\":\"%s\",\"digits\":%d,\"point\":%s,\"contract\":%s,\"tick_size\":%s,\"tick_value\":%s,\"vol_min\":%s,\"vol_max\":%s,\"vol_step\":%s,\"stops_level\":%d,\"freeze_level\":%d,\"trade_mode\":%d,\"swap_long\":%s,\"swap_short\":%s,\"margin_001\":%s,\"in_session\":%s},",
              SYM, Esc(SymbolInfoString(SYM, SYMBOL_DESCRIPTION)), (int)SymbolInfoInteger(SYM, SYMBOL_DIGITS), N(SymbolInfoDouble(SYM, SYMBOL_POINT), 5), N(SymbolInfoDouble(SYM, SYMBOL_TRADE_CONTRACT_SIZE)), N(SymbolInfoDouble(SYM, SYMBOL_TRADE_TICK_SIZE), 5),
              N(SymbolInfoDouble(SYM, SYMBOL_TRADE_TICK_VALUE), 5), N(SymbolInfoDouble(SYM, SYMBOL_VOLUME_MIN)), N(SymbolInfoDouble(SYM, SYMBOL_VOLUME_MAX)), N(SymbolInfoDouble(SYM, SYMBOL_VOLUME_STEP)), (int)SymbolInfoInteger(SYM, SYMBOL_TRADE_STOPS_LEVEL),
              (int)SymbolInfoInteger(SYM, SYMBOL_TRADE_FREEZE_LEVEL), (int)SymbolInfoInteger(SYM, SYMBOL_TRADE_MODE), N(SymbolInfoDouble(SYM, SYMBOL_SWAP_LONG)), N(SymbolInfoDouble(SYM, SYMBOL_SWAP_SHORT)), Margin(), B(sess));
   s += "\"positions\":[";
   int c = 0;
   for(int i = 0; i < PositionsTotal(); i++)
     {
      ulong k = PositionGetTicket(i); if(k == 0 || PositionGetString(POSITION_SYMBOL) != SYM) continue;
      s += (c++ ? "," : "") + StringFormat("{\"side\":\"%s\",\"lots\":%s,\"open\":%s,\"sl\":%s,\"tp\":%s,\"profit\":%s,\"swap\":%s,\"time\":%I64d,\"magic\":%I64d,\"comment\":\"%s\"}", PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? "BUY" : "SELL",
           N(PositionGetDouble(POSITION_VOLUME)), N(PositionGetDouble(POSITION_PRICE_OPEN)), N(PositionGetDouble(POSITION_SL)), N(PositionGetDouble(POSITION_TP)), N(PositionGetDouble(POSITION_PROFIT)), N(PositionGetDouble(POSITION_SWAP)),
           PositionGetInteger(POSITION_TIME), PositionGetInteger(POSITION_MAGIC), Esc(PositionGetString(POSITION_COMMENT)));
     }
   s += "],\"orders\":["; c = 0;
   for(int i = 0; i < OrdersTotal(); i++)
     {
      ulong k = OrderGetTicket(i); if(k == 0 || OrderGetString(ORDER_SYMBOL) != SYM) continue;
      s += (c++ ? "," : "") + StringFormat("{\"type\":\"%s\",\"lots\":%s,\"price\":%s,\"sl\":%s,\"tp\":%s,\"expires\":%I64d,\"magic\":%I64d}", EnumToString((ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE)), N(OrderGetDouble(ORDER_VOLUME_CURRENT)),
           N(OrderGetDouble(ORDER_PRICE_OPEN)), N(OrderGetDouble(ORDER_SL)), N(OrderGetDouble(ORDER_TP)), OrderGetInteger(ORDER_TIME_EXPIRATION), OrderGetInteger(ORDER_MAGIC));
     }
   Put("live.json", s + "]}");
  }

string Margin() { double m = 0; return(OrderCalcMargin(ORDER_TYPE_BUY, SYM, 0.01, SymbolInfoDouble(SYM, SYMBOL_ASK), m) ? N(m) : "0"); }

void Deals()
  {
   ulong now = GetTickCount64();
   if(!HistorySelect(TimeCurrent() - 60 * 86400, TimeCurrent() + 3600)) return;
   int n = HistoryDealsTotal();
   if(n == g_deals && now - g_dealsAt < 60000) return;
   string s = "{\"deals\":["; int c = 0;
   for(int i = 0; i < n; i++)
     {
      ulong t = HistoryDealGetTicket(i); if(t == 0) continue;
      long ty = HistoryDealGetInteger(t, DEAL_TYPE), en = HistoryDealGetInteger(t, DEAL_ENTRY);
      string k = ty == DEAL_TYPE_BALANCE ? "BALANCE" : ty == DEAL_TYPE_BUY ? "BUY" : ty == DEAL_TYPE_SELL ? "SELL" : "OTHER";
      s += (c++ ? "," : "") + StringFormat("{\"t\":%I64d,\"kind\":\"%s\",\"entry\":\"%s\",\"pos\":%I64d,\"lots\":%s,\"price\":%s,\"profit\":%s,\"costs\":%s,\"magic\":%I64d,\"sym\":\"%s\",\"reason\":%d}", HistoryDealGetInteger(t, DEAL_TIME), k, en == DEAL_ENTRY_IN ? "IN" : "OUT",
           HistoryDealGetInteger(t, DEAL_POSITION_ID) % 1000000, N(HistoryDealGetDouble(t, DEAL_VOLUME)), N(HistoryDealGetDouble(t, DEAL_PRICE)), N(HistoryDealGetDouble(t, DEAL_PROFIT)),
           N(HistoryDealGetDouble(t, DEAL_SWAP) + HistoryDealGetDouble(t, DEAL_COMMISSION) + HistoryDealGetDouble(t, DEAL_FEE)), HistoryDealGetInteger(t, DEAL_MAGIC), HistoryDealGetString(t, DEAL_SYMBOL), (int)HistoryDealGetInteger(t, DEAL_REASON));
     }
   if(Put("deals.json", s + "]}")) { g_deals = n; g_dealsAt = now; }
  }

void News()
  {
   ulong now = GetTickCount64(); if(g_newsAt && now - g_newsAt < 600000) return;
   MqlCalendarValue v[]; datetime t = TimeTradeServer();
   int n = CalendarValueHistory(v, t - 86400, t + 4 * 86400, NULL, "USD");
   string s = StringFormat("{\"ok\":%s,\"written\":%I64d,\"events\":[", B(n >= 0), (long)TimeGMT()); int c = 0;
   for(int i = 0; i < n; i++)
     {
      MqlCalendarEvent e; if(!CalendarEventById(v[i].event_id, e) || e.importance < CALENDAR_IMPORTANCE_MODERATE) continue;
      s += (c++ ? "," : "") + StringFormat("{\"t\":%I64d,\"name\":\"%s\",\"impact\":\"%s\"}", (long)v[i].time, Esc(e.name), e.importance == CALENDAR_IMPORTANCE_HIGH ? "HIGH" : "MEDIUM");
     }
   if(Put("news.json", s + "]}")) g_newsAt = now;
  }

void Reply(const string id, const string st, const string more)
  { Put("reply.json", StringFormat("{\"id\":\"%s\",\"status\":\"%s\",\"at\":%I64d%s}", id, st, (long)TimeGMT(), more)); Print("TAI_Bridge cmd ", id, " ", st, " ", more); }

// cmd.txt: one line  id;check|send;BUY|SELL;market|limit;price;sl;tp;lots;expiry_epoch
void Command()
  {
   int h = FileOpen(DIR + "cmd.txt", FILE_READ | FILE_TXT | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE);
   if(h == INVALID_HANDLE) return;
   string line = FileReadString(h); FileClose(h);
   string p[]; if(line == g_cmd || StringSplit(line, ';', p) != 9) return;
   bool first = (g_cmd == ""); g_cmd = line;
   if(first && p[1] != "check") { Reply(p[0], "REFUSED", ",\"why\":\"command was written before the bridge started\""); return; }
   bool buy = p[2] == "BUY", mkt = p[3] == "market"; MqlTick t; SymbolInfoTick(SYM, t);
   double px = mkt ? (buy ? t.ask : t.bid) : StringToDouble(p[4]), sl = StringToDouble(p[5]), tp = StringToDouble(p[6]), lots = StringToDouble(p[7]);
   double risk = lots * SymbolInfoDouble(SYM, SYMBOL_TRADE_CONTRACT_SIZE) * (MathAbs(px - sl) + (t.ask - t.bid));
   string why = "";
   if(p[2] != "BUY" && p[2] != "SELL") why = "bad side";
   else if(sl <= 0) why = "no stop loss";
   else if(buy ? sl >= px : sl <= px) why = "stop on the wrong side";
   else if(tp > 0 && (buy ? tp <= px : tp >= px)) why = "target on the wrong side";
   else if(lots <= 0 || lots > InpMaxLot + 1e-9) why = "lot above the hard cap";
   else if(risk > InpMaxRiskUsd) why = "risk above the hard cap";
   if(why != "") { Reply(p[0], "REFUSED", ",\"why\":\"" + why + "\",\"risk_usd\":" + N(risk)); return; }
   MqlTradeRequest q = {}; MqlTradeCheckResult r = {};
   q.action = mkt ? TRADE_ACTION_DEAL : TRADE_ACTION_PENDING; q.symbol = SYM; q.volume = lots; q.price = px; q.sl = sl; q.tp = tp; q.magic = InpMagic; q.deviation = 30;
   q.type = mkt ? (buy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL) : (buy ? ORDER_TYPE_BUY_LIMIT : ORDER_TYPE_SELL_LIMIT);
   long fm = SymbolInfoInteger(SYM, SYMBOL_FILLING_MODE);
   q.type_filling = !mkt ? ORDER_FILLING_RETURN : (fm & SYMBOL_FILLING_FOK) ? ORDER_FILLING_FOK : (fm & SYMBOL_FILLING_IOC) ? ORDER_FILLING_IOC : ORDER_FILLING_RETURN;
   if(!mkt) { q.type_time = ORDER_TIME_SPECIFIED; q.expiration = (datetime)StringToInteger(p[8]); }
   bool ok = OrderCheck(q, r);
   string more = StringFormat(",\"broker_ok\":%s,\"retcode\":%u,\"comment\":\"%s\",\"margin\":%s,\"risk_usd\":%s,\"price\":%s", B(ok), r.retcode, Esc(r.comment), N(r.margin), N(risk), N(px));
   if(p[1] == "check") { Reply(p[0], ok ? "CHECK_OK" : "CHECK_FAILED", more); return; }
   if(p[1] != "send") { Reply(p[0], "REFUSED", ",\"why\":\"unknown command\""); return; }
   if(!InpDemoExecution) { Reply(p[0], "REFUSED", more + ",\"why\":\"demo execution is locked\""); return; }
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO) { Reply(p[0], "REFUSED", ",\"why\":\"not a demo account\""); return; }
   if(FileIsExist(DIR + "KILL", FILE_COMMON)) { Reply(p[0], "REFUSED", ",\"why\":\"kill switch\""); return; }
   if(!ok) { Reply(p[0], "REFUSED", more + ",\"why\":\"broker check failed\""); return; }
   MqlTradeResult z = {}; bool sent = OrderSend(q, z);
   Reply(p[0], sent ? "SENT" : "SEND_FAILED", StringFormat(",\"retcode\":%u,\"price\":%s,\"risk_usd\":%s", z.retcode, N(z.price), N(risk)));
  }

void OnStart()
  {
   if(!SymbolSelect(SYM, true)) { Print("TAI_Bridge: XAUUSD not available"); return; }
   FolderCreate("AURELIA", FILE_COMMON);
   ArrayInitialize(g_lastBar, 0); ArrayInitialize(g_lastWrite, 0);
   Print("TAI_Bridge started, demo execution ", InpDemoExecution ? "ON" : "locked");
   while(!IsStopped())
     {
      Live();
      for(int k = 0; k < 7; k++) Bars(k, false);
      Deals(); News(); Command();
      Sleep(500);
     }
   Print("TAI_Bridge stopped");
  }
