//+------------------------------------------------------------------+
//| US30_TrendPullback_EA.mq5                                        |
//| Multi-timeframe trend-pullback EA for US30 (Dow Jones CFD)       |
//| D1 = bias, H4 = setup, H1 = entry trigger                        |
//| Spec: docs/mt5-ea/US30_EA_SPEC.md (v1.0) — code must match 1:1   |
//| Attach to an H1 chart of your broker's US30 symbol.              |
//+------------------------------------------------------------------+
#property copyright "trading-ai-app"
#property version   "1.00"
#property strict

#include <Trade\Trade.mqh>

//=== Inputs: strategy ===============================================
input group "Strategy"
input bool     AllowShorts        = false;   // Enable short trades (stricter D1 filter)
input int      SetupExpiryH4Bars  = 12;      // H4 bars an armed setup stays valid
input int      SwingLookbackH1    = 6;       // H1 bars for swing-point stop

input group "Risk / Money Management"
input double   RiskPercent        = 1.0;     // Risk per trade, % of equity (clamped 0.25-2.0)
input double   SL_ATR_Mult        = 1.5;     // Initial SL: ATR(14,H4) multiple
input double   TP_RMultiple       = 2.0;     // Take profit in R multiples
input double   BE_TriggerR        = 1.0;     // Move SL to break-even at +xR
input double   Trail_TriggerR     = 1.5;     // Start ATR trail at +xR
input double   Trail_ATR_Mult     = 1.0;     // Trail distance: ATR(14,H1) multiple
input double   DailyLossHaltPct   = 2.0;     // Halt for the day at -x% vs day-start equity
input double   MaxDDHaltPct       = 8.0;     // Disable EA at -x% vs equity high-water mark
input int      MaxTradesPerWeek   = 3;       // Max new entries per ISO week

input group "Filters (broker SERVER time)"
input int      SessA_StartHour    = 16;      // Session A start hour (cash open window)
input int      SessA_StartMin     = 35;
input int      SessA_EndHour      = 18;      // Session A end hour
input int      SessA_EndMin       = 30;
input int      SessB_StartHour    = 22;      // Session B start hour (power hour)
input int      SessB_StartMin     = 0;
input int      SessB_EndHour      = 22;      // Session B end hour
input int      SessB_EndMin       = 45;
input long     MaxSpreadPoints    = 600;     // Max spread in points to allow entry
input bool     CloseBeforeWeekend = true;    // Flatten Friday evening, no late-Friday entries
input int      WeekendCloseHour   = 22;      // Friday flatten hour (server time)
input int      WeekendCloseMin    = 30;
input bool     UseNewsBlackout    = false;   // Enable manual news blackout window (server time)
input int      NewsHour           = 21;      // Blackout event hour (e.g. FOMC 14:00 ET)
input int      NewsMinute         = 0;
input int      NewsBlockMinBefore = 15;
input int      NewsBlockMinAfter  = 15;

input group "Execution"
input long     MagicNumber        = 30193001;
input int      MaxRetries         = 3;       // Order send retries on transient errors
input string   EATag              = "US30TP";

//=== State ==========================================================
CTrade   trade;

int      hEmaD1 = INVALID_HANDLE, hAdxD1 = INVALID_HANDLE;
int      hEma20H4 = INVALID_HANDLE, hEma50H4 = INVALID_HANDLE;
int      hRsiH4 = INVALID_HANDLE, hAtrH4 = INVALID_HANDLE;
int      hEma20H1 = INVALID_HANDLE, hAtrH1 = INVALID_HANDLE;

datetime lastH1BarTime = 0;

// Armed setup state
int      setupDir       = 0;        // +1 long armed, -1 short armed, 0 none
datetime setupArmedH4   = 0;        // H4 bar time when armed
bool     setupRsiOk     = false;    // RSI pullback condition seen during current pullback

// Persistent guards (survive restarts via terminal global variables)
double   dayStartEquity = 0.0;
int      dayOfYearAtStart = -1;
double   equityHWM      = 0.0;
int      weekEntryCount = 0;
int      weekStamp      = 0;        // year*100 + ISO-ish week number
bool     haltedToday    = false;
bool     eaDisabled     = false;    // max-DD hard stop, manual re-enable (remove GV)

// Position tracking for R-based management
double   entryPrice = 0.0, initialRisk = 0.0; // risk = |entry - initial SL|

string GV(const string k) { return EATag + "_" + _Symbol + "_" + k; }

//+------------------------------------------------------------------+
int OnInit()
{
   trade.SetExpertMagicNumber(MagicNumber);
   trade.SetDeviationInPoints(20);

   hEmaD1   = iMA(_Symbol, PERIOD_D1, 50, 0, MODE_EMA, PRICE_CLOSE);
   hAdxD1   = iADX(_Symbol, PERIOD_D1, 14);
   hEma20H4 = iMA(_Symbol, PERIOD_H4, 20, 0, MODE_EMA, PRICE_CLOSE);
   hEma50H4 = iMA(_Symbol, PERIOD_H4, 50, 0, MODE_EMA, PRICE_CLOSE);
   hRsiH4   = iRSI(_Symbol, PERIOD_H4, 14, PRICE_CLOSE);
   hAtrH4   = iATR(_Symbol, PERIOD_H4, 14);
   hEma20H1 = iMA(_Symbol, PERIOD_H1, 20, 0, MODE_EMA, PRICE_CLOSE);
   hAtrH1   = iATR(_Symbol, PERIOD_H1, 14);

   if(hEmaD1==INVALID_HANDLE || hAdxD1==INVALID_HANDLE || hEma20H4==INVALID_HANDLE ||
      hEma50H4==INVALID_HANDLE || hRsiH4==INVALID_HANDLE || hAtrH4==INVALID_HANDLE ||
      hEma20H1==INVALID_HANDLE || hAtrH1==INVALID_HANDLE)
   {
      Print(EATag, ": failed to create indicator handles");
      return INIT_FAILED;
   }

   // Restore persistent guards
   equityHWM      = GlobalVariableCheck(GV("HWM"))  ? GlobalVariableGet(GV("HWM"))  : AccountInfoDouble(ACCOUNT_EQUITY);
   eaDisabled     = GlobalVariableCheck(GV("DIS"))  && GlobalVariableGet(GV("DIS")) > 0.5;
   weekEntryCount = GlobalVariableCheck(GV("WCNT")) ? (int)GlobalVariableGet(GV("WCNT")) : 0;
   weekStamp      = GlobalVariableCheck(GV("WSTMP"))? (int)GlobalVariableGet(GV("WSTMP")): 0;

   RestorePositionState();

   if(eaDisabled)
      Print(EATag, ": EA is DISABLED by max-drawdown halt. Delete global variable ", GV("DIS"), " to re-enable.");

   Print(EATag, ": initialized on ", _Symbol, " (attach chart must be H1; current=", EnumToString(_Period), ")");
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   IndicatorRelease(hEmaD1);   IndicatorRelease(hAdxD1);
   IndicatorRelease(hEma20H4); IndicatorRelease(hEma50H4);
   IndicatorRelease(hRsiH4);   IndicatorRelease(hAtrH4);
   IndicatorRelease(hEma20H1); IndicatorRelease(hAtrH1);
}

//+------------------------------------------------------------------+
void OnTick()
{
   // ---- every-tick risk layer -------------------------------------
   UpdateDayAnchor();
   UpdateHighWaterMark();

   if(eaDisabled) return;

   if(CheckMaxDDHalt())  return;   // may flatten + disable
   if(CheckDailyHalt())  return;   // may flatten + stand down for the day

   ManageOpenPosition();           // BE + trailing, every tick
   if(CloseBeforeWeekend) WeekendFlatten();

   // ---- once-per-closed-H1-bar signal layer -----------------------
   datetime h1 = iTime(_Symbol, PERIOD_H1, 0);
   if(h1 == 0 || h1 == lastH1BarTime) return;
   lastH1BarTime = h1;

   if(haltedToday) return;
   UpdateSetupState();

   if(HasOpenPosition()) return;
   if(!EntriesAllowedNow()) return;

   TryEnter();
}

//=== Bias / setup / trigger =========================================

// +1 long bias, -1 short bias (if allowed), 0 none. Closed D1 bars only.
int GetD1Bias()
{
   double ema[], adx[];
   ArraySetAsSeries(ema, true);                            // ema[0]=shift1 ... ema[2]=shift3
   ArraySetAsSeries(adx, true);
   if(CopyBuffer(hEmaD1, 0, 1, 3, ema) < 3) return 0;
   if(CopyBuffer(hAdxD1, 0, 1, 1, adx) < 1) return 0;
   double c1 = iClose(_Symbol, PERIOD_D1, 1);
   if(c1 <= 0) return 0;

   bool emaRising  = ema[0] > ema[2];
   bool emaFalling = ema[0] < ema[2];

   if(c1 > ema[0] && emaRising && adx[0] >= 20.0) return 1;
   if(AllowShorts && c1 < ema[0] && emaFalling && adx[0] >= 25.0) return -1;
   return 0;
}

// Arm / refresh / expire the H4 pullback setup. Called once per new H1 bar.
void UpdateSetupState()
{
   // Expire an armed setup after SetupExpiryH4Bars H4 bars
   if(setupDir != 0 && setupArmedH4 > 0)
   {
      int barsSince = iBarShift(_Symbol, PERIOD_H4, setupArmedH4);
      if(barsSince < 0 || barsSince > SetupExpiryH4Bars)
      {
         Print(EATag, ": setup expired (dir=", setupDir, ")");
         setupDir = 0; setupRsiOk = false; setupArmedH4 = 0;
      }
   }

   int bias = GetD1Bias();
   if(bias == 0) { setupDir = 0; setupRsiOk = false; return; }
   if(setupDir != 0 && setupDir != bias) { setupDir = 0; setupRsiOk = false; }

   double e20[2], e50[2], atr[2], rsi[2];
   if(CopyBuffer(hEma20H4, 0, 1, 1, e20) < 1) return;
   if(CopyBuffer(hEma50H4, 0, 1, 1, e50) < 1) return;
   if(CopyBuffer(hAtrH4,   0, 1, 1, atr) < 1) return;
   if(CopyBuffer(hRsiH4,   0, 1, 1, rsi) < 1) return;

   double h4High  = iHigh (_Symbol, PERIOD_H4, 1);
   double h4Low   = iLow  (_Symbol, PERIOD_H4, 1);
   double h4Close = iClose(_Symbol, PERIOD_H4, 1);
   datetime h4T   = iTime (_Symbol, PERIOD_H4, 1);
   if(h4Close <= 0 || atr[0] <= 0) return;

   double zTop = MathMax(e20[0], e50[0]);
   double zBot = MathMin(e20[0], e50[0]);

   if(bias > 0)
   {
      // Trend broken? disarm.
      if(h4Close < e50[0] - 1.0*atr[0]) { setupDir = 0; setupRsiOk = false; return; }
      if(rsi[0] < 55.0) setupRsiOk = true;
      // Price touched pullback zone [zBot - 0.25*ATR, zTop]
      if(h4Low <= zTop && h4Low >= zBot - 0.25*atr[0] && setupRsiOk)
      {
         if(setupDir != 1) Print(EATag, ": LONG setup armed @H4 ", TimeToString(h4T));
         setupDir = 1; setupArmedH4 = h4T;
      }
   }
   else // bias < 0, shorts enabled
   {
      if(h4Close > e50[0] + 1.0*atr[0]) { setupDir = 0; setupRsiOk = false; return; }
      if(rsi[0] > 45.0) setupRsiOk = true;
      if(h4High >= zBot && h4High <= zTop + 0.25*atr[0] && setupRsiOk)
      {
         if(setupDir != -1) Print(EATag, ": SHORT setup armed @H4 ", TimeToString(h4T));
         setupDir = -1; setupArmedH4 = h4T;
      }
   }
}

// H1 trigger on the last closed bar; sends the order if everything passes.
void TryEnter()
{
   if(setupDir == 0) return;

   double c1 = iClose(_Symbol, PERIOD_H1, 1), o1 = iOpen(_Symbol, PERIOD_H1, 1);
   double h2 = iHigh (_Symbol, PERIOD_H1, 2), l2 = iLow (_Symbol, PERIOD_H1, 2);
   double e20h1[2];
   if(CopyBuffer(hEma20H1, 0, 1, 1, e20h1) < 1) return;
   if(c1 <= 0 || h2 <= 0) return;

   bool longTrig  = (setupDir > 0) && (c1 > h2) && (c1 > o1) && (c1 > e20h1[0]);
   bool shortTrig = (setupDir < 0) && (c1 < l2) && (c1 < o1) && (c1 < e20h1[0]);
   if(!longTrig && !shortTrig) return;

   double atrH4[2];
   if(CopyBuffer(hAtrH4, 0, 1, 1, atrH4) < 1 || atrH4[0] <= 0) return;

   int dir = longTrig ? 1 : -1;
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double px  = (dir > 0) ? ask : bid;

   // Initial SL: further of (swing point over SwingLookbackH1 closed bars, entry -/+ SL_ATR_Mult*ATR(H4))
   double sl;
   if(dir > 0)
   {
      int idx = iLowest(_Symbol, PERIOD_H1, MODE_LOW, SwingLookbackH1, 1);
      double swing = (idx >= 0) ? iLow(_Symbol, PERIOD_H1, idx) : px;
      sl = MathMin(swing, px - SL_ATR_Mult*atrH4[0]);
   }
   else
   {
      int idx = iHighest(_Symbol, PERIOD_H1, MODE_HIGH, SwingLookbackH1, 1);
      double swing = (idx >= 0) ? iHigh(_Symbol, PERIOD_H1, idx) : px;
      sl = MathMax(swing, px + SL_ATR_Mult*atrH4[0]);
   }

   double riskDist = MathAbs(px - sl);
   long stopsLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   if(riskDist < stopsLevel * _Point || riskDist <= 0)
   {
      Print(EATag, ": stop distance too small (", DoubleToString(riskDist, _Digits), "), skip");
      return;
   }

   double tp  = (dir > 0) ? px + TP_RMultiple*riskDist : px - TP_RMultiple*riskDist;
   double lot = CalcLot(riskDist);
   if(lot <= 0) return;

   sl = NormalizeDouble(sl, _Digits);
   tp = NormalizeDouble(tp, _Digits);

   bool ok = false;
   for(int i = 0; i < MaxRetries && !ok; i++)
   {
      ok = (dir > 0) ? trade.Buy (lot, _Symbol, 0.0, sl, tp, EATag)
                     : trade.Sell(lot, _Symbol, 0.0, sl, tp, EATag);
      uint rc = trade.ResultRetcode();
      if(!ok)
      {
         Print(EATag, ": order attempt ", i+1, " failed, retcode=", rc, " (", trade.ResultRetcodeDescription(), ")");
         if(rc != TRADE_RETCODE_REQUOTE && rc != TRADE_RETCODE_PRICE_CHANGED && rc != TRADE_RETCODE_PRICE_OFF)
            break; // non-transient: don't hammer the server
      }
   }
   if(!ok) return;

   entryPrice  = trade.ResultPrice() > 0 ? trade.ResultPrice() : px;
   initialRisk = riskDist;
   setupDir = 0; setupRsiOk = false; setupArmedH4 = 0;

   BumpWeekCounter();
   Print(EATag, ": ", (dir>0?"LONG":"SHORT"), " opened lot=", DoubleToString(lot,2),
         " @", DoubleToString(entryPrice,_Digits), " SL=", DoubleToString(sl,_Digits),
         " TP=", DoubleToString(tp,_Digits), " (week trade #", weekEntryCount, ")");
}

//=== Filters ========================================================

bool EntriesAllowedNow()
{
   // weekly cap
   RollWeekCounter();
   if(weekEntryCount >= MaxTradesPerWeek) return false;

   MqlDateTime t; TimeToStruct(TimeCurrent(), t);

   // Friday: no entries after session A when weekend-flat is on
   if(CloseBeforeWeekend && t.day_of_week == 5)
   {
      int nowMin = t.hour*60 + t.min;
      if(nowMin > SessA_EndHour*60 + SessA_EndMin) return false;
   }

   // session windows
   int nowM = t.hour*60 + t.min;
   bool inA = nowM >= SessA_StartHour*60+SessA_StartMin && nowM <= SessA_EndHour*60+SessA_EndMin;
   bool inB = nowM >= SessB_StartHour*60+SessB_StartMin && nowM <= SessB_EndHour*60+SessB_EndMin;
   if(!inA && !inB) return false;

   // spread
   long spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   if(spread > MaxSpreadPoints) return false;

   // news blackout (manual daily window)
   if(UseNewsBlackout)
   {
      int newsM = NewsHour*60 + NewsMinute;
      if(nowM >= newsM - NewsBlockMinBefore && nowM <= newsM + NewsBlockMinAfter) return false;
   }
   return true;
}

//=== Risk layer =====================================================

double CalcLot(double slDistance)
{
   double riskPct   = MathMin(MathMax(RiskPercent, 0.25), 2.0);
   double equity    = AccountInfoDouble(ACCOUNT_EQUITY);
   double riskMoney = equity * riskPct / 100.0;

   double tickVal  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickVal <= 0 || tickSize <= 0) { Print(EATag, ": bad tick value/size"); return 0; }

   double lossPerLot = slDistance / tickSize * tickVal;
   if(lossPerLot <= 0) return 0;

   double lot  = riskMoney / lossPerLot;
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);

   lot = MathFloor(lot/step) * step;
   if(lot < vmin)
   {
      // min lot would exceed intended risk — check by how much before accepting
      double minRiskPct = vmin * lossPerLot / equity * 100.0;
      if(minRiskPct > riskPct * 1.5)
      {
         Print(EATag, ": min lot risks ", DoubleToString(minRiskPct,2), "% > 1.5x intended, skip trade");
         return 0;
      }
      lot = vmin;
   }
   if(lot > vmax) lot = vmax;
   return NormalizeDouble(lot, 2);
}

void UpdateDayAnchor()
{
   MqlDateTime t; TimeToStruct(TimeCurrent(), t);
   if(t.day_of_year != dayOfYearAtStart)
   {
      dayOfYearAtStart = t.day_of_year;
      dayStartEquity   = AccountInfoDouble(ACCOUNT_EQUITY);
      haltedToday      = false;
   }
}

void UpdateHighWaterMark()
{
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   if(eq > equityHWM)
   {
      equityHWM = eq;
      GlobalVariableSet(GV("HWM"), equityHWM);
   }
}

bool CheckDailyHalt()
{
   if(haltedToday) return true;
   if(dayStartEquity <= 0) return false;
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   if((dayStartEquity - eq) / dayStartEquity * 100.0 >= DailyLossHaltPct)
   {
      Print(EATag, ": DAILY LOSS HALT (-", DailyLossHaltPct, "%). Flattening; no entries until tomorrow.");
      FlattenAll();
      haltedToday = true;
      return true;
   }
   return false;
}

bool CheckMaxDDHalt()
{
   if(equityHWM <= 0) return false;
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   if((equityHWM - eq) / equityHWM * 100.0 >= MaxDDHaltPct)
   {
      Print(EATag, ": MAX DRAWDOWN HALT (-", MaxDDHaltPct, "% from HWM). EA DISABLED — manual re-enable required (delete GV ", GV("DIS"), ").");
      FlattenAll();
      eaDisabled = true;
      GlobalVariableSet(GV("DIS"), 1.0);
      return true;
   }
   return false;
}

//=== Position management ===========================================

bool HasOpenPosition()
{
   for(int i = PositionsTotal()-1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == MagicNumber) return true;
   }
   return false;
}

void RestorePositionState()
{
   // After restart: rebuild entry/risk from the live position so BE/trailing still work
   for(int i = PositionsTotal()-1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol ||
         PositionGetInteger(POSITION_MAGIC) != MagicNumber) continue;
      entryPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl  = PositionGetDouble(POSITION_SL);
      initialRisk = (sl > 0) ? MathAbs(entryPrice - sl) : 0;
      Print(EATag, ": restored open position state after restart (entry=",
            DoubleToString(entryPrice,_Digits), ", risk=", DoubleToString(initialRisk,_Digits), ")");
   }
}

void ManageOpenPosition()
{
   if(!PositionSelect(_Symbol)) return;
   if(PositionGetInteger(POSITION_MAGIC) != MagicNumber) return;
   if(initialRisk <= 0) return;

   long   type = PositionGetInteger(POSITION_TYPE);
   double sl   = PositionGetDouble(POSITION_SL);
   double tp   = PositionGetDouble(POSITION_TP);
   double bid  = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask  = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double spr  = ask - bid;

   double atrH1[2];
   bool haveAtr = (CopyBuffer(hAtrH1, 0, 1, 1, atrH1) >= 1 && atrH1[0] > 0);

   if(type == POSITION_TYPE_BUY)
   {
      double profitR = (bid - entryPrice) / initialRisk;
      double newSL = sl;
      if(profitR >= BE_TriggerR && sl < entryPrice)
         newSL = entryPrice + spr;                       // break-even + spread buffer
      if(haveAtr && profitR >= Trail_TriggerR)
         newSL = MathMax(newSL, bid - Trail_ATR_Mult*atrH1[0]);
      newSL = NormalizeDouble(newSL, _Digits);
      if(newSL > sl + _Point && newSL < bid)
         trade.PositionModify(_Symbol, newSL, tp);
   }
   else if(type == POSITION_TYPE_SELL)
   {
      double profitR = (entryPrice - ask) / initialRisk;
      double newSL = sl;
      if(profitR >= BE_TriggerR && (sl == 0 || sl > entryPrice))
         newSL = entryPrice - spr;
      if(haveAtr && profitR >= Trail_TriggerR)
      {
         double t = ask + Trail_ATR_Mult*atrH1[0];
         newSL = (newSL == 0) ? t : MathMin(newSL, t);
      }
      newSL = NormalizeDouble(newSL, _Digits);
      if((sl == 0 || newSL < sl - _Point) && newSL > ask)
         trade.PositionModify(_Symbol, newSL, tp);
   }
}

void WeekendFlatten()
{
   MqlDateTime t; TimeToStruct(TimeCurrent(), t);
   if(t.day_of_week != 5) return;
   int nowM = t.hour*60 + t.min;
   if(nowM >= WeekendCloseHour*60 + WeekendCloseMin && HasOpenPosition())
   {
      Print(EATag, ": weekend flatten");
      FlattenAll();
   }
}

void FlattenAll()
{
   for(int i = PositionsTotal()-1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == MagicNumber)
         trade.PositionClose(tk);
   }
}

//=== Weekly counter =================================================

int CurrentWeekStamp()
{
   MqlDateTime t; TimeToStruct(TimeCurrent(), t);
   // Simple week id: year*100 + week-of-year approximated from day_of_year and weekday
   int week = (t.day_of_year - t.day_of_week + 10) / 7;
   return t.year*100 + week;
}

void RollWeekCounter()
{
   int ws = CurrentWeekStamp();
   if(ws != weekStamp)
   {
      weekStamp = ws;
      weekEntryCount = 0;
      GlobalVariableSet(GV("WSTMP"), weekStamp);
      GlobalVariableSet(GV("WCNT"), weekEntryCount);
   }
}

void BumpWeekCounter()
{
   RollWeekCounter();
   weekEntryCount++;
   GlobalVariableSet(GV("WCNT"), weekEntryCount);
}
//+------------------------------------------------------------------+
