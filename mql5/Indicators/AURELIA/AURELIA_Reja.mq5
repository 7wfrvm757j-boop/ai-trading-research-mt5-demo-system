//+------------------------------------------------------------------+
//| AURELIA_Reja.mq5 - draws the analyst's plan on an XAUUSD chart.  |
//| Reads Common\Files\AURELIA\plan.txt (key=value) every 2 seconds. |
//| It only draws: there is no trade function in this file.          |
//+------------------------------------------------------------------+
#property strict
#property version "1.00"
#property indicator_chart_window
#property indicator_plots 0
const string PRE = "AURREJA_", FILE = "AURELIA\\plan.txt";
string g_text = "", g_state = "";

int OnInit() { EventSetTimer(2); Step(); return(INIT_SUCCEEDED); }
void OnDeinit(const int reason) { EventKillTimer(); ObjectsDeleteAll(0, PRE); ChartRedraw(); }
void OnTimer() { Step(); }
int OnCalculate(const int total, const int prev, const int begin, const double &price[]) { return(total); }

string Field(const string body, const string key)
  {
   string x = "\n" + body, k = "\n" + key + "="; int a = StringFind(x, k); if(a < 0) return("");
   a += StringLen(k); int b = StringFind(x, "\n", a); string v = StringSubstr(x, a, b < 0 ? -1 : b - a); StringTrimRight(v); return(v);
  }
double Num(const string body, const string key) { return(StringToDouble(Field(body, key))); }
bool Dark() { long c = ChartGetInteger(0, CHART_COLOR_BACKGROUND); return(((c & 255) * 299 + ((c >> 8) & 255) * 587 + ((c >> 16) & 255) * 114) / 1000 < 128); }
void Base(const string n, const color c, const int w, const int style)
  {
   ObjectSetInteger(0, n, OBJPROP_COLOR, c); ObjectSetInteger(0, n, OBJPROP_WIDTH, w); ObjectSetInteger(0, n, OBJPROP_STYLE, style);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false); ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
  }
void Line(const string k, const datetime a, const double p, const datetime b, const double q, const color c, const int w = 2, const int style = STYLE_SOLID)
  { string n = PRE + k; ObjectCreate(0, n, OBJ_TREND, 0, a, p, b, q); Base(n, c, w, style); ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false); }
void Box(const string k, const datetime a, const double p, const datetime b, const double q, const color c)
  { string n = PRE + k; ObjectCreate(0, n, OBJ_RECTANGLE, 0, a, p, b, q); Base(n, c, 1, STYLE_SOLID); ObjectSetInteger(0, n, OBJPROP_FILL, true); ObjectSetInteger(0, n, OBJPROP_BACK, true); }
void Text(const string k, const datetime a, const double p, const string s, const color c, const bool above, const int size = 10)
  {
   string n = PRE + k; ObjectCreate(0, n, OBJ_TEXT, 0, a, p); Base(n, c, 1, STYLE_SOLID); ObjectSetString(0, n, OBJPROP_TEXT, s); ObjectSetString(0, n, OBJPROP_FONT, "Arial Bold");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, size); ObjectSetInteger(0, n, OBJPROP_ANCHOR, above ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER);
  }
void Tag(const string k, const datetime a, const double p, const color c) { string n = PRE + k; ObjectCreate(0, n, OBJ_ARROW_RIGHT_PRICE, 0, a, p); Base(n, c, 1, STYLE_SOLID); }
void Note(const int row, const string s, const color c)
  {
   string n = PRE + "note" + IntegerToString(row); ObjectCreate(0, n, OBJ_LABEL, 0, 0, 0); Base(n, c, 1, STYLE_SOLID); ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_LOWER); ObjectSetInteger(0, n, OBJPROP_ANCHOR, ANCHOR_LEFT_LOWER);
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, 12); ObjectSetInteger(0, n, OBJPROP_YDISTANCE, 14 + 20 * row); ObjectSetString(0, n, OBJPROP_TEXT, s); ObjectSetString(0, n, OBJPROP_FONT, "Arial"); ObjectSetInteger(0, n, OBJPROP_FONTSIZE, 10);
  }
void State(const string s) { if(s == g_state) return; g_state = s; Print("AURELIA_Reja: ", s); int h = FileOpen("AURELIA\\plan_status.txt", FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON); if(h != INVALID_HANDLE) { FileWriteString(h, s); FileClose(h); } }

void Step()
  {
   if(StringFind(_Symbol, "XAUUSD") != 0) { Comment("AURELIA_Reja faqat XAUUSD grafigida ishlaydi"); return; }
   int h = FileOpen(FILE, FILE_READ | FILE_BIN | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE); if(h == INVALID_HANDLE) return;
   uchar u[]; uint cnt = FileReadArray(h, u); FileClose(h); string t = cnt > 0 ? CharArrayToString(u, 0, (int)cnt, CP_UTF8) : ""; StringReplace(t, "\r", "");
   datetime until = (datetime)StringToInteger(Field(t, "until")); bool over = until > 0 && TimeCurrent() >= until; string key = t + (over ? "#" : "") + (Dark() ? "d" : "l"); if(key == g_text) return; g_text = key;
   ObjectsDeleteAll(0, PRE); if(Field(t, "end") != "1") { ChartRedraw(); return; }          // a file without its last line is not drawn
   double e = Num(t, "entry"), sl = Num(t, "sl"), tp = Num(t, "tp"); datetime a = (datetime)StringToInteger(Field(t, "from")), b = (datetime)StringToInteger(Field(t, "to")), left = (datetime)StringToInteger(Field(t, "left")); int dir = Field(t, "dir") == "BUY" ? 1 : -1;
   if(e <= 0 || (e - sl) * dir <= 0 || (tp - e) * dir <= 0 || b <= a) { State("reja xato, chizilmadi: " + Field(t, "id")); ChartRedraw(); return; }
   bool d = Dark(); color ink = d ? clrWhite : C'29,28,26', red = d ? C'240,96,84' : C'201,55,44', green = d ? C'60,190,135' : C'19,138,94', up = d ? C'222,140,100' : C'184,84,47', dn = d ? C'110,170,240' : C'42,111,187';
   Box("risk", a, e, b, sl, d ? C'66,26,24' : C'246,220,215'); Box("gain", a, e, b, tp, d ? C'16,54,40' : C'218,236,227');
   Line("sl", a, sl, b, sl, red, 3); Line("en", a, e, b, e, ink, 3); Line("tp", a, tp, b, tp, green, 3); Tag("sl_t", b, sl, red); Tag("en_t", b, e, ink); Tag("tp_t", b, tp, green);
   Text("sl_x", a, sl, Field(t, "sl_text"), red, dir < 0); Text("en_x", a, e, Field(t, "entry_text"), ink, true); Text("tp_x", a, tp, Field(t, "tp_text"), green, dir > 0);
   string L[], q[]; int n = StringSplit(Field(t, "levels"), ';', L); for(int i = 0; i < n; i++) if(StringSplit(L[i], '|', q) == 3) { double p = StringToDouble(q[0]); color c = p > e - 0.0001 ? up : dn; Line("lv" + IntegerToString(i), left, p, a, p, c, 1, STYLE_DASH); Text("lx" + IntegerToString(i), left, p, q[1], c, q[2] == "up", 9); }
   string P[]; n = StringSplit(Field(t, "path"), ';', P); datetime pt = 0; double pp = 0; for(int i = 0; i < n; i++) if(StringSplit(P[i], '|', q) == 2) { datetime x = (datetime)StringToInteger(q[0]); double y = StringToDouble(q[1]); if(pt > 0) { string k = "pa" + IntegerToString(i); Line(k, pt, pp, x, y, ink, 1, STYLE_DOT); if(i == n - 1) { ObjectDelete(0, PRE + k); string m = PRE + k; ObjectCreate(0, m, OBJ_ARROWED_LINE, 0, pt, pp, x, y); Base(m, ink, 1, STYLE_DOT); } } pt = x; pp = y; }
   Note(2, Field(t, "title") + (over ? "   MUDDATI TUGADI" : ""), over ? red : ink); Note(1, Field(t, "note1"), ink); Note(0, Field(t, "note2"), ink);
   ChartSetInteger(0, CHART_SHIFT, true); ChartRedraw(); State("chizildi: " + Field(t, "id") + ", " + EnumToString((ENUM_TIMEFRAMES)_Period) + (over ? ", muddati tugagan" : ""));
  }
