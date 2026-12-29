//+------------------------------------------------------------------+
//| AURELIA_Robot.mq5 - executes one structured order on a DEMO      |
//| account, and only after checking every rule again by itself.     |
//| In : Common\Files\<InpDir>\command.txt   (key=value, SHA-256)    |
//| Out: reply.json, status.json, used.txt   Stop: a KILL file       |
//| It never looks for trades itself. It refuses to start on a real  |
//| account. InpAllowed lists the strategies that passed every test; |
//| it is empty by default, so by default nothing can be traded.     |
//+------------------------------------------------------------------+
#property strict
#property version "1.10"
input string InpDir        = "AURELIA\\bot"; // folder in Common\Files
input string InpAllowed    = "";             // strategies that passed every test, comma separated; empty = none
input long   InpMagic      = 2026400;
input double InpRiskPct    = 0.5;            // % of balance per trade, never above the hard cap
input double InpDailyLoss  = 3.0;            // % of the day's starting balance, whole account
input double InpMaxSpread  = 0.50;           // USD
input double InpMinNetRR   = 0.8;            // reward to risk after costs
input int    InpMaxOwn     = 1;              // own positions and orders
input int    InpMaxAccount = 1;              // all XAUUSD positions and orders of the account
input double InpLossUsd    = 15.0;           // USD, loss of the day at which trading stops; a new trade must also fit inside what is left; 0 = off
input double InpGoalUsd    = 40.0;           // USD, closed profit of the day after which no new trade is opened; 0 = off
input int    InpMaxStreak  = 2;              // own losing trades in a row today; 0 = off
input int    InpCommandSec = 60;             // a command older than this is refused
input int    InpTickSec    = 15;             // a quote older than this is refused
input bool   InpSelfTest   = false;          // Strategy Tester only: runs the built-in test list
input bool   InpFeed       = false;          // Strategy Tester only: takes commands prepared by test/chain.mjs at their own time

const string SYM = "XAUUSD";
const string REQ[16] = {"v","symbol","direction","type","entry","sl","tp","lot","risk_usd","signal_id","strategy","timestamp","expiry","case","claude","risk_manager"};
const double CAP_RISK_PCT = 0.5, CAP_RISK_USD = 25.0, CAP_LOT = 0.10, SLIP = 0.05, COMM = 0.06;
const int DAY = 86400, FROM = 3 * 3600, TILL = 21 * 3600, FLAT = 81900, MAXHOLD = 480 * 60;
struct Cmd { string id, strat, kase; int dir; bool lim; double entry, sl, tp, lot, risk; long ts, exp; };
string g_last = "", g_used = "|", g_reply = "", g_note = "kutmoqda"; ulong g_statusAt = 0;
// overrides of the test list; they are only ever set inside the Strategy Tester
bool t_real = false, t_offline = false; double t_day = 0, t_spread = 0; int t_tick = 0; double g_loss = 0, g_goal = 0; int g_streak = 0;

string N(const double v, const int d = 2) { return(DoubleToString(v, d)); }
long   Now() { return((long)TimeTradeServer()); }
string Path(const string f) { return(InpDir + "\\" + f); }
string ReadAll(const string f)
  {
   int h = FileOpen(Path(f), FILE_READ | FILE_BIN | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE); if(h == INVALID_HANDLE) return("");
   uchar u[]; uint n = FileReadArray(h, u); FileClose(h); return(n > 0 ? CharArrayToString(u, 0, (int)n, CP_ACP) : "");
  }
bool WriteAll(const string f, const string text)
  {
   int h = FileOpen(Path(f + ".tmp"), FILE_WRITE | FILE_BIN | FILE_COMMON); if(h == INVALID_HANDLE) return(false);
   uchar u[]; int n = StringToCharArray(text, u, 0, WHOLE_ARRAY, CP_UTF8) - 1; if(n > 0) FileWriteArray(h, u, 0, n); FileClose(h);
   return(FileMove(Path(f + ".tmp"), FILE_COMMON, Path(f), FILE_COMMON | FILE_REWRITE));
  }
string Sha(const string s)
  {
   uchar d[], k[], r[]; int n = StringToCharArray(s, d, 0, WHOLE_ARRAY, CP_ACP) - 1; ArrayResize(d, n); if(CryptEncode(CRYPT_HASH_SHA256, d, k, r) <= 0) return("");
   string x = ""; for(int i = 0; i < ArraySize(r); i++) x += StringFormat("%02x", r[i]); return(x);
  }
bool Killed() { return(FileIsExist(Path("KILL"), FILE_COMMON) || (!InpSelfTest && !InpFeed && FileIsExist("AURELIA\\KILL", FILE_COMMON))); }
// the mode reads as demo while no account is open, so a login is needed too
bool IsDemo() { return(!t_real && AccountInfoInteger(ACCOUNT_LOGIN) > 0 && AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO); }
bool Online() { return(!t_offline && (MQLInfoInteger(MQL_TESTER) || TerminalInfoInteger(TERMINAL_CONNECTED) != 0)); }
bool Allowed(const string s) { return(s != "" && StringFind("," + InpAllowed + ",", "," + s + ",") >= 0); }
double Limit() { return(MathMin(AccountInfoDouble(ACCOUNT_BALANCE) * MathMin(InpRiskPct, CAP_RISK_PCT) / 100.0, CAP_RISK_USD)); }

int Count(const bool own)
  {
   int c = 0;
   for(int i = 0; i < PositionsTotal(); i++) if(PositionGetTicket(i) > 0 && PositionGetString(POSITION_SYMBOL) == SYM && (!own || PositionGetInteger(POSITION_MAGIC) == InpMagic)) c++;
   for(int i = 0; i < OrdersTotal(); i++) if(OrderGetTicket(i) > 0 && OrderGetString(ORDER_SYMBOL) == SYM && (!own || OrderGetInteger(ORDER_MAGIC) == InpMagic)) c++;
   return(c);
  }
// result of today for the whole account, closed and floating
double DayResult()
  {
   long n = Now(); double s = 0; if(!HistorySelect((datetime)(n - n % DAY), (datetime)(n + 3600))) return(-1e9);
   for(int i = 0; i < HistoryDealsTotal(); i++)
     { ulong t = HistoryDealGetTicket(i); long y = HistoryDealGetInteger(t, DEAL_TYPE); if(y != DEAL_TYPE_BUY && y != DEAL_TYPE_SELL) continue; s += HistoryDealGetDouble(t, DEAL_PROFIT) + HistoryDealGetDouble(t, DEAL_SWAP) + HistoryDealGetDouble(t, DEAL_COMMISSION) + HistoryDealGetDouble(t, DEAL_FEE); }
   return(s);
  }
// own losing trades in a row today, counted from the latest one
int Streak()
  {
   long n = Now(); int c = 0; if(!HistorySelect((datetime)(n - n % DAY), (datetime)(n + 3600))) return(99);
   for(int i = 0; i < HistoryDealsTotal(); i++)
     { ulong t = HistoryDealGetTicket(i); if(HistoryDealGetInteger(t, DEAL_MAGIC) != InpMagic && StringFind(g_used, "|" + HistoryDealGetString(t, DEAL_COMMENT) + "|") < 0) continue; if(HistoryDealGetInteger(t, DEAL_ENTRY) == DEAL_ENTRY_IN) continue;
      c = HistoryDealGetDouble(t, DEAL_PROFIT) + HistoryDealGetDouble(t, DEAL_SWAP) + HistoryDealGetDouble(t, DEAL_COMMISSION) + HistoryDealGetDouble(t, DEAL_FEE) < 0 ? c + 1 : 0; }
   return(c);
  }
// USD that may still be lost today
double Left() { return(g_loss <= 0 ? 1e9 : g_loss + DayResult() + AccountInfoDouble(ACCOUNT_EQUITY) - AccountInfoDouble(ACCOUNT_BALANCE)); }
bool DayBlocked(string &why)
  {
   double done = DayResult(), fl = AccountInfoDouble(ACCOUNT_EQUITY) - AccountInfoDouble(ACCOUNT_BALANCE), lim = (t_day > 0 ? t_day : InpDailyLoss) / 100.0 * (AccountInfoDouble(ACCOUNT_BALANCE) - done);
   if(g_goal > 0 && done >= g_goal) { why = "kunlik foyda maqsadi bajarilgan: " + N(done); return(true); } if(g_streak > 0 && Streak() >= g_streak) { why = "ketma-ket zarar: " + IntegerToString(Streak()) + " ta"; return(true); } if(g_loss > 0) lim = MathMin(lim, g_loss);
   if(done + fl > -lim) return(false); why = "kunlik zarar limiti: " + N(done + fl) + " / -" + N(lim); return(true);
  }
bool Seen(const string id)
  {
   if(StringFind(g_used, "|" + id + "|") >= 0) return(true);
   for(int i = 0; i < PositionsTotal(); i++) if(PositionGetTicket(i) > 0 && PositionGetString(POSITION_COMMENT) == id) return(true);
   for(int i = 0; i < OrdersTotal(); i++) if(OrderGetTicket(i) > 0 && OrderGetString(ORDER_COMMENT) == id) return(true);
   if(HistorySelect((datetime)(Now() - 30 * DAY), (datetime)(Now() + 3600))) for(int i = 0; i < HistoryOrdersTotal(); i++) if(HistoryOrderGetString(HistoryOrderGetTicket(i), ORDER_COMMENT) == id) return(true);
   return(false);
  }
string Field(const string body, const string k) { int a = StringFind("\n" + body, "\n" + k + "="); if(a < 0) return(""); a += StringLen(k) + 1; int b = StringFind(body, "\n", a); return(b < 0 ? "" : StringSubstr(body, a, b - a)); }

// Every rule again, from MT5's own data. "" means the order may be sent.
string Validate(const string raw, Cmd &c, MqlTradeRequest &q)
  {
   int cut = StringFind(raw, "\nsum="); if(cut < 0) return("nazorat yigindisi yoq"); string body = StringSubstr(raw, 0, cut + 1), sum = StringSubstr(raw, cut + 5); StringTrimRight(sum); if(sum != Sha(body)) return("nazorat yigindisi notogri");
   c.id = Field(body, "signal_id"); for(int i = 0; i < 16; i++) if(Field(body, REQ[i]) == "") return("maydon yoq: " + REQ[i]);
   string dir = Field(body, "direction"), type = Field(body, "type"); c.strat = Field(body, "strategy"); c.kase = Field(body, "case"); c.dir = dir == "BUY" ? 1 : dir == "SELL" ? -1 : 0; c.lim = type == "limit";
   c.entry = StringToDouble(Field(body, "entry")); c.sl = StringToDouble(Field(body, "sl")); c.tp = StringToDouble(Field(body, "tp")); c.lot = StringToDouble(Field(body, "lot")); c.risk = StringToDouble(Field(body, "risk_usd")); c.ts = StringToInteger(Field(body, "timestamp")); c.exp = StringToInteger(Field(body, "expiry"));
   if(Field(body, "v") != "1") return("buyruq versiyasi notanish"); if(Field(body, "symbol") != SYM || _Symbol != SYM) return("instrument XAUUSD emas"); if(c.dir == 0) return("yonalish notogri"); if(type != "market" && type != "limit") return("order turi notogri");
   if(Field(body, "claude") != "APPROVED:" + dir) return("Claude tasdigi yoq"); if(Field(body, "risk_manager") != "APPROVED:" + c.id) return("Risk Manager tasdigi yoq");
   if(StringFind(c.id, "A-" + c.strat + "-") != 0 || StringLen(c.id) > 31) return("signal ID notogri"); if(!Allowed(c.strat)) return("strategiya sinovdan otmagan: " + c.strat);
   if(!IsDemo()) return("hisob DEMO emas"); if(Killed()) return("Kill Switch yoqilgan"); if(!Online()) return("MT5 aloqasi uzilgan"); if(!MQLInfoInteger(MQL_TRADE_ALLOWED) || !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED)) return("MT5 da Algo Trading ochiq emas");
   long now = Now(); if(now - c.ts > InpCommandSec || c.ts - now > 5) return("buyruq eskirgan"); if(c.exp <= now) return("signal muddati otgan"); if(c.exp - now > 5 * 3600) return("signal muddati juda uzun"); long sec = now % DAY; if(sec < FROM || sec >= TILL) return("savdo soatidan tashqari");
   if(Seen(c.id)) return("takroriy signal"); if(Count(true) >= InpMaxOwn) return("ochiq savdo limiti (robot)"); if(Count(false) >= InpMaxAccount) return("ochiq savdo limiti (hisob)"); string w = ""; if(DayBlocked(w)) return(w);
   MqlTick t; if(!SymbolInfoTick(SYM, t)) return("narx yoq"); if(now - (long)t.time + t_tick > InpTickSec) return("narx eskirgan"); double spread = t.ask - t.bid + t_spread; if(spread <= 0 || spread > InpMaxSpread) return("spred katta: " + N(spread));
   double px = c.dir > 0 ? t.ask : t.bid, e = c.lim ? c.entry : px; if(c.sl <= 0) return("Stop Loss yoq"); double dist = (e - c.sl) * c.dir, win = (c.tp - e) * c.dir; if(dist <= 0) return("Stop Loss notogri tomonda"); if(c.tp <= 0 || win <= 0) return("Take Profit notogri tomonda");
   if(dist < 1.0 || dist < SymbolInfoInteger(SYM, SYMBOL_TRADE_STOPS_LEVEL) * _Point) return("Stop Loss juda yaqin"); if((win - COMM) / (dist + SLIP + COMM) < InpMinNetRR) return("Risk/Reward past"); if(!c.lim && MathAbs(px - c.entry) > 0.25 * dist) return("narx qochgan"); if(c.lim && (px - c.entry) * c.dir <= 0) return("limit narxi otib ketgan");
   double step = SymbolInfoDouble(SYM, SYMBOL_VOLUME_STEP), per = 0; if(!OrderCalcProfit(c.dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, SYM, 1.0, e, c.sl, per)) return("risk hisoblanmadi"); per = -per + (spread + 2 * SLIP) * SymbolInfoDouble(SYM, SYMBOL_TRADE_CONTRACT_SIZE);
   if(c.lot < SymbolInfoDouble(SYM, SYMBOL_VOLUME_MIN) - 1e-9 || c.lot > CAP_LOT + 1e-9 || MathAbs(c.lot / step - MathRound(c.lot / step)) > 1e-6) return("lot notogri"); double risk = per * c.lot; if(risk > Limit() + 0.005) return("risk limitdan yuqori: " + N(risk) + " / " + N(Limit())); if(risk > Left() + 0.005) return("kunlik zarar limitiga sigmaydi: " + N(risk) + " / " + N(Left())); if(MathAbs(risk - c.risk) > MathMax(0.5, 0.15 * risk)) return("aytilgan risk mos emas: " + N(c.risk) + " / " + N(risk)); c.risk = risk;
   ZeroMemory(q); q.symbol = SYM; q.volume = c.lot; q.price = NormalizeDouble(e, _Digits); q.sl = NormalizeDouble(c.sl, _Digits); q.tp = NormalizeDouble(c.tp, _Digits); q.magic = InpMagic; q.comment = c.id; q.deviation = 30; long fm = SymbolInfoInteger(SYM, SYMBOL_FILLING_MODE);
   if(c.lim) { q.action = TRADE_ACTION_PENDING; q.type = c.dir > 0 ? ORDER_TYPE_BUY_LIMIT : ORDER_TYPE_SELL_LIMIT; q.type_filling = ORDER_FILLING_RETURN; q.type_time = ORDER_TIME_SPECIFIED; q.expiration = (datetime)c.exp; }
   else { q.action = TRADE_ACTION_DEAL; q.type = c.dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL; q.type_filling = (fm & SYMBOL_FILLING_FOK) != 0 ? ORDER_FILLING_FOK : (fm & SYMBOL_FILLING_IOC) != 0 ? ORDER_FILLING_IOC : ORDER_FILLING_RETURN; }
   MqlTradeCheckResult r = {}; if(!OrderCheck(q, r)) return("broker rad etdi: " + IntegerToString(r.retcode) + " " + r.comment);
   return("");
  }
void Reply(const string id, const string st, const string why, const string more = "")
  {
   string w = why; StringReplace(w, "\"", "'"); StringReplace(w, "\\", "/"); g_reply = st + (why == "" ? "" : ": " + why); g_note = id + " " + g_reply;
   WriteAll("reply.json", StringFormat("{\"id\":\"%s\",\"status\":\"%s\",\"why\":\"%s\",\"at\":%I64d,\"gmt\":%I64d%s}", id, st, w, Now(), (long)TimeGMT(), more)); Print("AURELIA_Robot ", g_note);
  }
void Process(const string raw)
  {
   Cmd c = {}; MqlTradeRequest q = {}; string why = Validate(raw, c, q); string id = c.id; StringReplace(id, "\"", ""); StringReplace(id, "\\", ""); if(why != "") { Reply(id, "REFUSED", why); return; }
   g_used += c.id + "|"; if(!WriteAll("used.txt", g_used)) { Reply(id, "REFUSED", "signal IDsi saqlanmadi"); return; }          // remembered before sending, so a crash cannot send it twice
   MqlTradeResult r = {}; bool ok = OrderSend(q, r); if(!ok || (r.retcode != TRADE_RETCODE_DONE && r.retcode != TRADE_RETCODE_PLACED)) { Reply(id, "FAILED", IntegerToString(r.retcode) + " " + r.comment); return; }
   Reply(id, c.lim ? "PLACED" : "OPENED", "", StringFormat(",\"direction\":\"%s\",\"price\":%s,\"sl\":%s,\"tp\":%s,\"lot\":%s,\"risk_usd\":%s", c.dir > 0 ? "BUY" : "SELL", N(c.lim ? q.price : r.price), N(q.sl), N(q.tp), N(q.volume), N(c.risk)));
  }
bool CloseIt(const ulong k, const string why)
  {
   if(!PositionSelectByTicket(k)) return(false); MqlTradeRequest q = {}; MqlTradeResult r = {}; bool buy = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY; long fm = SymbolInfoInteger(SYM, SYMBOL_FILLING_MODE);
   q.action = TRADE_ACTION_DEAL; q.position = k; q.symbol = SYM; q.volume = PositionGetDouble(POSITION_VOLUME); q.type = buy ? ORDER_TYPE_SELL : ORDER_TYPE_BUY; q.price = SymbolInfoDouble(SYM, buy ? SYMBOL_BID : SYMBOL_ASK); q.deviation = 100; q.magic = InpMagic; q.type_filling = (fm & SYMBOL_FILLING_FOK) != 0 ? ORDER_FILLING_FOK : (fm & SYMBOL_FILLING_IOC) != 0 ? ORDER_FILLING_IOC : ORDER_FILLING_RETURN;
   Print("AURELIA_Robot closes: ", why); return(OrderSend(q, r));
  }
// only its own trades: the tested exit times, expired orders, a missing stop, and no waiting orders after a kill
void Manage()
  {
   long now = Now(); bool kill = Killed();
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     { ulong k = PositionGetTicket(i); if(k == 0 || PositionGetString(POSITION_SYMBOL) != SYM || PositionGetInteger(POSITION_MAGIC) != InpMagic) continue; long o = PositionGetInteger(POSITION_TIME);
      if(PositionGetDouble(POSITION_SL) <= 0) CloseIt(k, "Stop Loss yoq"); else if(now >= o + MAXHOLD || now >= o - o % DAY + FLAT) CloseIt(k, "vaqt tugadi"); }
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     { ulong k = OrderGetTicket(i); if(k == 0 || OrderGetString(ORDER_SYMBOL) != SYM || OrderGetInteger(ORDER_MAGIC) != InpMagic) continue; long x = OrderGetInteger(ORDER_TIME_EXPIRATION);
      if(kill || (x > 0 && now >= x)) { MqlTradeRequest q = {}; MqlTradeResult r = {}; q.action = TRADE_ACTION_REMOVE; q.order = k; if(OrderSend(q, r)) Print("AURELIA_Robot removes its order: ", kill ? "kill" : "expired"); } }
  }
void Status()
  {
   ulong t = GetTickCount64(); if(g_statusAt && t - g_statusAt < 1000) return; g_statusAt = t;
   WriteAll("status.json", StringFormat("{\"version\":\"1.10\",\"gmt\":%I64d,\"server_time\":%I64d,\"mode\":\"%s\",\"online\":%s,\"trade_allowed\":%s,\"killed\":%s,\"allowed\":\"%s\",\"magic\":%I64d,\"own\":%d,\"account\":%d,\"limit_usd\":%s,\"day\":%s,\"streak\":%d,\"loss_usd\":%s,\"goal_usd\":%s,\"last\":\"%s\"}", (long)TimeGMT(), Now(), IsDemo() ? "DEMO" : "NOT DEMO", Online() ? "true" : "false",
            MQLInfoInteger(MQL_TRADE_ALLOWED) && TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ? "true" : "false", Killed() ? "true" : "false", InpAllowed, InpMagic, Count(true), Count(false), N(Limit()), N(DayResult()), Streak(), N(g_loss), N(g_goal), g_note));
   Comment("AURELIA robot (DEMO)  ", Killed() ? "KILL SWITCH" : "tayyor", "\nRuxsatli strategiya: ", InpAllowed == "" ? "yo'q, savdo ochilmaydi" : InpAllowed, "\nOxirgi buyruq: ", g_note);
  }
void Poll() { string x = ReadAll("command.txt"); if(x == "" || x == g_last) return; g_last = x; Process(x); }
int OnInit()
  {
   g_loss = InpLossUsd; g_goal = InpGoalUsd; g_streak = InpMaxStreak;
   if(_Symbol != SYM) { Print("AURELIA_Robot: only XAUUSD"); return(INIT_FAILED); }
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) != ACCOUNT_TRADE_MODE_DEMO) { Print("AURELIA_Robot: not a demo account, it will not run"); return(INIT_FAILED); }
   if((InpSelfTest || InpFeed) && !MQLInfoInteger(MQL_TESTER)) return(INIT_FAILED); if(InpSelfTest && InpFeed) { Print("AURELIA_Robot: choose one test mode"); return(INIT_FAILED); } if((InpSelfTest || InpFeed) && InpDir == "AURELIA\\bot") return(INIT_FAILED);
   FolderCreate("AURELIA", FILE_COMMON); FolderCreate(InpDir, FILE_COMMON); if(InpFeed) { FileDelete(Path("used.txt"), FILE_COMMON); FileDelete(Path("command.txt"), FILE_COMMON); FileDelete(Path("KILL"), FILE_COMMON); FileDelete(Path("chain.csv"), FILE_COMMON); } if(InpSelfTest) { FileDelete(Path("used.txt"), FILE_COMMON); FileDelete(Path("command.txt"), FILE_COMMON); FileDelete(Path("KILL"), FILE_COMMON); FileDelete(Path("selftest.csv"), FILE_COMMON); }
   string u = ReadAll("used.txt"); if(u != "") g_used = u; g_last = ReadAll("command.txt"); EventSetMillisecondTimer(500); Print("AURELIA_Robot started, allowed strategies: ", InpAllowed == "" ? "none" : InpAllowed); return(INIT_SUCCEEDED);
  }
void OnDeinit(const int reason) { EventKillTimer(); Comment(""); if(InpSelfTest) TestEnd(); if(InpFeed) FeedEnd(); }
void OnTimer() { if(InpSelfTest || InpFeed) return; Poll(); Manage(); Status(); }
void OnTick() { if(InpSelfTest) { SelfTest(); return; } if(InpFeed) Feed(); static long at = 0; long n = Now(); if(n != at) { at = n; Manage(); } }

//==================== test list, Strategy Tester only ====================
int T_step = 0, T_ok = 0, T_all = 0, T_no = 0; long T_at = 0; string T_id = "", T_cmd = ""; double T_risk = 0, T_win = 0, T_open = 0, T_sl = 0, T_tp = 0; string T_out = "", T_strat = "TEST"; bool T_goal = false; int T_run = 0;   // T_run: the test's own count of losses in a row
void Mark(const string name, const bool ok, const string got) { T_all++; if(ok) T_ok++; T_out += StringFormat("%s;%s;%s;%s\n", TimeToString((datetime)Now(), TIME_DATE | TIME_MINUTES), ok ? "PASS" : "FAIL", name, got); Print("TEST ", ok ? "PASS " : "FAIL ", name, " | ", got); }
// a correct command for the present price; f=v replaces one field
string Make(const int dir, const bool lim, const double dist, const double rr, const string f = "", const string v = "", const bool resum = true, const int expiry = 600, const double away = 3.0)
  {
   MqlTick t; SymbolInfoTick(SYM, t); double e = dir > 0 ? t.ask : t.bid; if(lim) e -= dir * away; double sl = NormalizeDouble(e - dir * dist, 2), tp = NormalizeDouble(e + dir * rr * dist, 2), per = 100 * (dist + t.ask - t.bid + 0.1), lot = MathMin(0.10, MathFloor(Limit() / per / 0.01) * 0.01); string d = dir > 0 ? "BUY" : "SELL"; if(f != "signal_id") T_id = StringFormat("A-%s-%05d", T_strat, ++T_no); else T_id = v;
   string val[16]; val[0] = "1"; val[1] = SYM; val[2] = d; val[3] = lim ? "limit" : "market"; val[4] = N(e); val[5] = N(sl); val[6] = N(tp); val[7] = N(lot); val[8] = N(lot * per); val[9] = T_id; val[10] = T_strat; val[11] = IntegerToString(Now()); val[12] = IntegerToString(Now() + expiry); val[13] = "case-1"; val[14] = "APPROVED:" + d; val[15] = "APPROVED:" + T_id;
   T_risk = lot * per; T_win = lot * 100 * rr * dist; T_sl = sl; T_tp = tp; string good = ""; for(int i = 0; i < 16; i++) good += REQ[i] + "=" + val[i] + "\n"; string b = ""; for(int i = 0; i < 16; i++) { if(REQ[i] == f && v == "-") continue; b += REQ[i] + "=" + (REQ[i] == f ? v : val[i]) + "\n"; }
   return(b + "sum=" + Sha(resum ? b : good) + "\n");
  }
string Give(const string cmd) { WriteAll("command.txt", cmd); g_reply = ""; Poll(); return(g_reply); }
void Refuse(const string name, const string cmd, const string expect) { int n = PositionsTotal() + OrdersTotal(); string r = Give(cmd); Mark(name, StringFind(r, "REFUSED") == 0 && StringFind(r, expect) >= 0 && PositionsTotal() + OrdersTotal() == n, r); }
double LastProfit(string &how)
  { HistorySelect(0, TimeCurrent() + DAY); for(int i = HistoryDealsTotal() - 1; i >= 0; i--) { ulong k = HistoryDealGetTicket(i); if(HistoryDealGetInteger(k, DEAL_ENTRY) == DEAL_ENTRY_OUT) { how = EnumToString((ENUM_DEAL_REASON)HistoryDealGetInteger(k, DEAL_REASON)); return(HistoryDealGetDouble(k, DEAL_PROFIT)); } } return(0); }
void OpenOne(const string name, const int dir, const double dist, const double rr)
  {
   string r = Give(Make(dir, false, dist, rr)); bool s = PositionsTotal() == 1 && PositionSelect(SYM); T_open = s ? PositionGetDouble(POSITION_PRICE_OPEN) : 0; bool ok = s && r == "OPENED" && MathAbs(PositionGetDouble(POSITION_SL) - T_sl) < 0.011 && MathAbs(PositionGetDouble(POSITION_TP) - T_tp) < 0.011 && PositionGetString(POSITION_COMMENT) == T_id && PositionGetInteger(POSITION_MAGIC) == InpMagic && (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) == (dir > 0) && T_risk <= Limit() + 0.005;
   Mark(name, ok, s ? StringFormat("%s, open %s SL %s TP %s lot %s, planned risk %s of %s", r, N(T_open), N(PositionGetDouble(POSITION_SL)), N(PositionGetDouble(POSITION_TP)), N(PositionGetDouble(POSITION_VOLUME)), N(T_risk), N(Limit())) : r); T_at = Now();
  }
void Closed(const string name)
  { string how = ""; double p = LastProfit(how); bool ok = how == "DEAL_REASON_SL" ? p < 0 && -p <= T_risk * 1.10 : how == "DEAL_REASON_TP" ? p > 0 && MathAbs(p - T_win) <= MathMax(0.6, 0.10 * T_win) : false; Mark(name, ok, StringFormat("%s, result %s, planned loss up to %s, planned win %s", how, N(p), N(T_risk), N(T_win))); }
void SelfTest()
  {
   Manage(); long now = Now(), sec = now % DAY; int st = T_step; if(st < 26 && PositionsTotal() == 0 && (sec < 10 * 3600 || sec > 15 * 3600)) return; if(now < T_at) return;
   if(st == 0)
     {
      Refuse("checksum broken", Make(1, false, 5, 2, "lot", "0.05", false), "nazorat"); Refuse("field missing", Make(1, false, 5, 2, "expiry", "-"), "maydon"); Refuse("other symbol", Make(1, false, 5, 2, "symbol", "EURUSD"), "XAUUSD"); Refuse("bad direction", Make(1, false, 5, 2, "direction", "HOLD"), "yonalish");
      Refuse("no Claude approval", Make(1, false, 5, 2, "claude", "NO"), "Claude"); Refuse("Claude approved the other side", Make(1, false, 5, 2, "claude", "APPROVED:SELL"), "Claude"); Refuse("no Risk Manager approval", Make(1, false, 5, 2, "risk_manager", "NO"), "Risk Manager"); Refuse("signal id of another strategy", Make(1, false, 5, 2, "strategy", "RETEST"), "signal ID");
      T_strat = "RETEST"; Refuse("strategy that did not pass its tests", Make(1, false, 5, 2), "sinovdan otmagan"); T_strat = "TEST"; Refuse("no stop loss", Make(1, false, 5, 2, "sl", "0"), "Stop Loss"); Refuse("stop on the wrong side", Make(1, false, 5, 2, "sl", "99999"), "Stop Loss"); Refuse("no target", Make(1, false, 5, 2, "tp", "0"), "Take Profit"); Refuse("reward too small", Make(1, false, 5, 0.5), "Risk/Reward");
      Refuse("stop too close", Make(1, false, 0.5, 3), "juda yaqin"); Refuse("lot above the cap", Make(1, false, 5, 2, "lot", "0.50"), "lot"); Refuse("lot above the risk limit", Make(1, false, 5, 2, "lot", "0.10"), "risk limitdan"); Refuse("wrong risk amount", Make(1, false, 5, 2, "risk_usd", "1.00"), "aytilgan risk"); Refuse("entry far from the price", Make(1, false, 5, 2, "entry", "100.00"), "qochgan");
      Refuse("command too old", Make(1, false, 5, 2, "timestamp", IntegerToString(now - 300)), "eskirgan"); Refuse("command from the future", Make(1, false, 5, 2, "timestamp", IntegerToString(now + 300)), "eskirgan"); Refuse("signal expired", Make(1, false, 5, 2, "expiry", IntegerToString(now - 1)), "muddati");
      t_real = true; Refuse("account is not demo", Make(1, false, 5, 2), "DEMO"); t_real = false; t_offline = true; Refuse("connection lost", Make(1, false, 5, 2), "aloqasi"); t_offline = false; t_tick = 60; Refuse("stale price", Make(1, false, 5, 2), "narx eskirgan"); t_tick = 0; t_spread = 1; Refuse("wide spread", Make(1, false, 5, 2), "spred"); t_spread = 0;
      WriteAll("KILL", "test"); Refuse("kill switch", Make(1, false, 5, 2), "Kill"); FileDelete(Path("KILL"), FILE_COMMON); T_step = 1; return;
     }
   if(st == 1) { OpenOne("BUY opens with SL, TP and lot", 1, 5, 1.5); T_step = 2; return; }
   if(st == 2) { string same = ReadAll("command.txt"); g_last = ""; string r = Give(same); Mark("the same command again", StringFind(r, "takroriy") >= 0 && PositionsTotal() == 1, r); Refuse("a second position", Make(-1, false, 5, 2), "ochiq savdo limiti"); T_step = 3; return; }
   if(st == 3) { if(PositionsTotal() == 0) { Closed("BUY closes at SL or TP as planned"); string h = "", w = ""; T_run = LastProfit(h) < 0 ? 1 : 0; g_streak = 2; bool b = DayBlocked(w); g_streak = 0; Mark("one losing trade does not stop trading", T_run == 1 && Streak() == 1 && !b, StringFormat("robot %d, test %d %s", Streak(), T_run, w)); T_step = 4; T_at = now + 60; } return; }
   if(st == 4) { OpenOne("SELL opens with SL, TP and lot", -1, 4, 2); T_step = 5; return; }
   if(st == 5) { if(PositionsTotal() == 0) { Closed("SELL closes at SL or TP as planned"); string h = ""; T_run = LastProfit(h) < 0 ? T_run + 1 : 0; Mark("losses in a row are counted", T_run == 2 && Streak() == T_run, StringFormat("robot %d, test %d", Streak(), T_run)); g_streak = 2; Refuse("two losses in a row", Make(1, false, 5, 2), "ketma-ket"); g_streak = 0; T_step = 20; T_at = now + 60; } return; }
   if(st == 20) { string r = Give(Make(1, true, 5, 2, "", "", true, 900, 60)); Mark("BUY LIMIT is placed", r == "PLACED" && OrdersTotal() == 1, r); T_step = 21; T_at = now + 1200; return; }
   if(st == 21) { Mark("an unfilled order is removed at expiry", OrdersTotal() == 0 && PositionsTotal() == 0, StringFormat("orders %d", OrdersTotal())); string r = Give(Make(-1, true, 5, 2, "", "", true, 7200, 60)); WriteAll("KILL", "test"); Manage(); Mark("kill switch removes the waiting order", r == "PLACED" && OrdersTotal() == 0, StringFormat("%s, orders left %d", r, OrdersTotal())); FileDelete(Path("KILL"), FILE_COMMON); T_step = 22; T_at = now + 60; return; }
   if(st == 22) { OpenOne("a position for the kill test", 1, 12, 2); WriteAll("KILL", "test"); Manage(); Mark("kill switch leaves an open position with its stop", PositionsTotal() == 1 && PositionSelect(SYM) && PositionGetDouble(POSITION_SL) > 0, "open positions " + IntegerToString(PositionsTotal())); FileDelete(Path("KILL"), FILE_COMMON); T_step = 23; return; }
   if(st == 23) { if(PositionsTotal() == 0) { string how = ""; double p = LastProfit(how); long h = now - T_at; Mark("position ends by stop, target or time limit", how != "DEAL_REASON_EXPERT" || h >= MAXHOLD - 60 || sec >= FLAT, StringFormat("%s after %d min, %s", how, (int)(h / 60), N(p))); T_run = p < 0 ? T_run + 1 : 0; Mark("a winning trade sets the count back", p > 0 && Streak() == 0, StringFormat("result %s, robot %d", N(p), Streak())); T_step = 24; T_at = now + 60; } return; }
   if(st == 24) { double d = DayResult(); if(d > 0 && !T_goal) { T_goal = true; g_goal = d * 0.5; Refuse("goal of the day reached", Make(1, false, 5, 2), "foyda maqsadi"); g_goal = 0; } if(d >= 0) { if(Count(false) == 0 && T_no < 400) { OpenOne("trade to reach a losing day", T_no % 2 == 1 ? 1 : -1, 3, 3); T_step = 25; } return; } t_day = -d / AccountInfoDouble(ACCOUNT_BALANCE) * 100 * 0.5; Refuse("daily loss limit", Make(1, false, 5, 2), "kunlik zarar"); t_day = 0; g_loss = -d * 0.5; Refuse("daily loss in USD", Make(1, false, 5, 2), "kunlik zarar limiti"); g_loss = -d + 5; Refuse("trade larger than what may still be lost today", Make(1, false, 5, 2), "sigmaydi"); g_loss = 0; T_step = 26; return; }
   if(st == 25) { if(PositionsTotal() == 0) { Closed("that trade closes as planned"); T_step = 24; T_at = now + 60; } return; }
   // the two time limits: a wide trade is opened on each day until one is still open when the limit comes
   if(st == 26 || st == 28)
     { long from = st == 26 ? 10 * 3600 : 20 * 3600 + 1800; if(sec < from || sec > from + 600) return; string r = Give(Make(1, false, MathFloor(Limit()) - 1, 2)); if(r == "OPENED") { T_step++; T_at = now; } else { Mark("a trade for the time limit", false, r); T_at = now + 3600; } return; }
   if(st == 27 || st == 29)
     {
      if(PositionsTotal() > 0) return; string how = ""; double p = LastProfit(how); long held = now - T_at; if(how != "DEAL_REASON_EXPERT") { T_step--; return; }
      if(st == 27) { Mark("closed by the 8 hour limit", MathAbs((double)(held - MAXHOLD)) < 120, StringFormat("after %d min, result %s", (int)(held / 60), N(p))); T_step = 28; } else { Mark("closed at 22:45 before the session ends", sec >= FLAT && sec < FLAT + 120, StringFormat("at %s, result %s", TimeToString((datetime)now, TIME_MINUTES), N(p))); T_step = 99; TesterStop(); } return;
     }
  }
void TestEnd() { if(T_step < 99) Mark("the list ran to its end", false, "stopped at step " + IntegerToString(T_step)); else Mark("the list ran to its end", true, "all steps"); T_out += StringFormat("TOTAL;%d of %d passed\n", T_ok, T_all); WriteAll("selftest.csv", T_out); }
double OnTester() { return(T_all > 0 ? 100.0 * T_ok / T_all : 0); }
// commands made by the real Node chain for past moments: each is handed over at its own time, then checked against what MT5 really opened
int F_i = 0; string F_out = "", F_next = ""; long F_ts = 0;
void Feed()
  {
   long now = Now(); if(F_next == "") { if(F_ts < 0) return; F_next = ReadAll("feed_" + IntegerToString(F_i) + ".txt"); if(F_next == "") { F_ts = -1; return; } F_ts = StringToInteger(Field(F_next, "timestamp")); }
   if(now < F_ts) return; string x = F_next; F_next = ""; F_i++;
   WriteAll("command.txt", x); g_reply = ""; Poll(); string id = Field(x, "signal_id"), got = "nothing opened"; bool same = false; int n = 0;
   for(int i = 0; i < PositionsTotal(); i++) if(PositionGetTicket(i) > 0 && PositionGetString(POSITION_COMMENT) == id)
     { n++; same = N(PositionGetDouble(POSITION_SL)) == Field(x, "sl") && N(PositionGetDouble(POSITION_TP)) == Field(x, "tp") && N(PositionGetDouble(POSITION_VOLUME)) == Field(x, "lot") && (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) == (Field(x, "direction") == "BUY"); got = StringFormat("open %s SL %s TP %s lot %s", N(PositionGetDouble(POSITION_PRICE_OPEN)), N(PositionGetDouble(POSITION_SL)), N(PositionGetDouble(POSITION_TP)), N(PositionGetDouble(POSITION_VOLUME))); }
   for(int i = 0; i < OrdersTotal(); i++) if(OrderGetTicket(i) > 0 && OrderGetString(ORDER_COMMENT) == id)
     { n++; same = N(OrderGetDouble(ORDER_SL)) == Field(x, "sl") && N(OrderGetDouble(ORDER_TP)) == Field(x, "tp") && N(OrderGetDouble(ORDER_PRICE_OPEN)) == Field(x, "entry") && N(OrderGetDouble(ORDER_VOLUME_CURRENT)) == Field(x, "lot"); got = StringFormat("waiting %s SL %s TP %s lot %s", N(OrderGetDouble(ORDER_PRICE_OPEN)), N(OrderGetDouble(ORDER_SL)), N(OrderGetDouble(ORDER_TP)), N(OrderGetDouble(ORDER_VOLUME_CURRENT))); }
   F_out += StringFormat("%s;%s;%s %s %s entry %s SL %s TP %s lot %s;%s;%s\n", TimeToString((datetime)now, TIME_DATE | TIME_SECONDS), n == 1 && same ? "SAME" : n == 0 ? "NOT OPENED" : "DIFFERENT", id, Field(x, "direction"), Field(x, "type"), Field(x, "entry"), Field(x, "sl"), Field(x, "tp"), Field(x, "lot"), g_reply, got);
  }
void FeedEnd()
  {
   HistorySelect(0, TimeCurrent() + DAY);
   for(int i = 0; i < HistoryDealsTotal(); i++) { ulong k = HistoryDealGetTicket(i); if(HistoryDealGetInteger(k, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue; F_out += StringFormat("%s;CLOSED;%s;%s;%s\n", TimeToString((datetime)HistoryDealGetInteger(k, DEAL_TIME), TIME_DATE | TIME_SECONDS), HistoryDealGetString(k, DEAL_COMMENT), EnumToString((ENUM_DEAL_REASON)HistoryDealGetInteger(k, DEAL_REASON)), N(HistoryDealGetDouble(k, DEAL_PROFIT))); }
   WriteAll("chain.csv", F_out);
  }
