//+------------------------------------------------------------------+
//| TAI_DrawPlan.mq5  (drawing only, sends no orders)                |
//| Reads Common\Files\TAI_analyst\xau_plan.csv written by           |
//| analysis/xau_analyst.py and draws zones / levels / labels on the |
//| current XAUUSD chart, then saves a screenshot to                 |
//| MQL5\Files\TAI_analyst\xau_chart.png                             |
//| CSV rows: type;name;t1;p1;t2;p2;color;text                       |
//|   type = RECT | HLINE | TREND | TEXT   (times "yyyy.mm.dd hh:mi")|
//+------------------------------------------------------------------+
#property strict
input int InpShotW = 1800;
input int InpShotH = 1000;

void OnStart()
  {
   if(_Symbol != "XAUUSD") { Print("TAI_DrawPlan: XAUUSD chart only"); return; }
   ObjectsDeleteAll(0, "TAI_");
   int h = FileOpen("TAI_analyst\\xau_plan.csv", FILE_READ | FILE_ANSI | FILE_TXT | FILE_COMMON);
   if(h == INVALID_HANDLE) { Print("TAI_DrawPlan: plan file not found"); return; }
   int n = 0;
   while(!FileIsEnding(h))
     {
      string ln = FileReadString(h);
      string f[]; if(StringSplit(ln, ';', f) < 8) continue;
      string nm = "TAI_" + f[1];
      datetime t1 = StringToTime(f[2]), t2 = StringToTime(f[4]);
      double p1 = StringToDouble(f[3]), p2 = StringToDouble(f[5]);
      color c = (color)StringToInteger(f[6]);
      bool ok = false;
      if(f[0] == "RECT")  { ok = ObjectCreate(0, nm, OBJ_RECTANGLE, 0, t1, p1, t2, p2); ObjectSetInteger(0, nm, OBJPROP_FILL, true); ObjectSetInteger(0, nm, OBJPROP_BACK, true); }
      if(f[0] == "HLINE") { ok = ObjectCreate(0, nm, OBJ_HLINE, 0, 0, p1); }
      if(f[0] == "TREND") { ok = ObjectCreate(0, nm, OBJ_TREND, 0, t1, p1, t2, p2); ObjectSetInteger(0, nm, OBJPROP_RAY_RIGHT, true); }
      if(f[0] == "TEXT")  { ok = ObjectCreate(0, nm, OBJ_TEXT, 0, t1, p1); ObjectSetString(0, nm, OBJPROP_TEXT, f[7]); ObjectSetInteger(0, nm, OBJPROP_FONTSIZE, 9); }
      if(!ok) continue;
      ObjectSetInteger(0, nm, OBJPROP_COLOR, c);
      ObjectSetString(0, nm, OBJPROP_TOOLTIP, f[7]);
      if(f[0] == "HLINE") ObjectSetString(0, nm, OBJPROP_TEXT, f[7]);
      n++;
     }
   FileClose(h);
   ChartSetInteger(0, CHART_SHOW_OBJECT_DESCR, true);
   ChartRedraw(0);
   Sleep(500);
   bool shot = ChartScreenShot(0, "TAI_analyst\\xau_chart.png", InpShotW, InpShotH, ALIGN_RIGHT);
   PrintFormat("TAI_DrawPlan: %d objects, screenshot=%s", n, shot ? "MQL5\\Files\\TAI_analyst\\xau_chart.png" : "FAILED");
  }
