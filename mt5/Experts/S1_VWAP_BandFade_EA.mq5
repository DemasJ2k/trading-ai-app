//+------------------------------------------------------------------+
//|                                        S1_VWAP_BandFade_EA.mq5   |
//|                                                                  |
//|  Strategy S1 - VWAP Band Mean Reversion                          |
//|                                                                  |
//|  Sources of truth, in precedence order:                          |
//|    1. The Trading Mentorship - Ch.7 (rules), Ch.5 (risk),        |
//|       Ch.3 (regime), Ch.15 (blocks), Ch.16 (journal)             |
//|    2. S1 Autotrader Build Specification v1.0                     |
//|                                                                  |
//|  The nine-gate S1 CONFIRMATION CHECKLIST (Ch.7 p.28) is          |
//|  implemented literally. Directive D1: ALL gates must pass.       |
//|  There is no scoring, no majority, no "close enough".            |
//|                                                                  |
//|  Deployment: attach ONE instance per symbol, on an M5 chart.     |
//|  Cross-symbol state (daily stop, portfolio risk) is shared       |
//|  between instances through terminal global variables.            |
//|                                                                  |
//|  EDUCATIONAL SOFTWARE. NOT FINANCIAL ADVICE.                     |
//|  Ships with Execute = false (directive D5). Twenty journalled    |
//|  shadow evaluations come before that flag is touched.            |
//+------------------------------------------------------------------+
#property copyright "trading-ai-app"
#property link      "docs/mt5-ea/S1_EA_SPEC_COMPLIANCE.md"
#property version   "1.00"
#property description "S1 VWAP Band Mean Reversion - nine-gate execution engine"

#include <Trade\Trade.mqh>

//====================================================================
//  ENUMS
//====================================================================
enum ENUM_GATE_STATUS
{
   GATE_PASS = 0,     // condition satisfied
   GATE_FAIL = 1,     // condition not satisfied
   GATE_VETO = 2,     // hard block; short-circuits remaining gates
   GATE_NA   = 3      // not evaluated (short-circuited)
};

enum ENUM_VWAP_ANCHOR
{
   ANCHOR_BROKER_DAY   = 0,   // exchange session / broker daily reset (indices)
   ANCHOR_SYDNEY_FIXED = 1    // fixed Sydney wall-clock hour (gold, crypto)
};

enum ENUM_STOP_RULE
{
   STOP_BOOK_FURTHER = 0,     // Ch.7 rule 7: whichever is FURTHER  (recommended)
   STOP_SPEC_MAX     = 1      // Build spec s11 pseudocode: max()   (tighter)
};

//====================================================================
//  INPUTS
//====================================================================
//====================================================================
//  INPUTS  —  deliberately small.
//
//  Everything the book FIXES is a constant below, not an input. Ch.7's
//  thresholds are rules, not tuning knobs; exposing them as inputs is
//  how "setup drift" (spec s19) gets into a system. What remains here
//  is what genuinely varies: your account, your broker, your symbol,
//  and the two filters you may consciously choose to switch off.
//====================================================================
input group "──────── MODE ────────"
input bool   InpExecute          = false;   // Execute live: false = SHADOW MODE (journal only)
input long   InpMagic            = 810001;  // Magic number
input double InpRiskPercent      = 0.5;     // Risk % per trade (0.5 learning, 1.0 hard max)

input group "──────── FILTERS (switching these off is a RULE CHANGE) ────────"
input bool   InpUseNewsFilter    = true;    // Gate 1: block around red-folder news
input bool   InpUseSessionFilter = true;    // Gate 2: Asia block only + 16:45 hard flat
input int    InpBrokerGMTOffset  = 2;       // Your broker's GMT offset (2 or 3 typically)

input group "──────── PER-SYMBOL ────────"
input ENUM_VWAP_ANCHOR InpVWAPAnchor = ANCHOR_BROKER_DAY; // Indices: broker-day. Gold/crypto: Sydney-fixed
input int    InpAnchorSydneyHour = 10;      // Anchor hour if Sydney-fixed (gold, crypto)
input double InpMaxSpreadATRMult = 0.15;    // Reject if spread > x*ATR (0.15 index/gold, 0.25 crypto)

input group "──────── VARIANT UNDER TEST ────────"
input ENUM_STOP_RULE InpStopRule = STOP_BOOK_FURTHER;  // Book Ch.7 r7 FURTHER, or spec's literal max()

input group "──────── DIAGNOSTICS ────────"
input bool   InpJournalEnabled   = true;    // CSV row per bar per direction (directive D7)
input bool   InpVerboseLog       = true;    // Print the blocking gate when it changes
input string InpTelegramToken    = "";      // Optional. Empty = notifications off
input string InpTelegramChatID   = "";      // Optional

//====================================================================
//  BOOK CONSTANTS  —  these are RULES. Do not turn them into inputs.
//  Every value is traceable to a chapter or to the build spec.
//====================================================================
// Execution
const int    S1_SLIPPAGE_POINTS   = 20;
const string S1_COMMENT           = "S1";

// Ch.5 house rules
const double S1_MAX_RISK_PCT      = 1.0;    // 1% maximum, ever
const double S1_DAILY_STOP_R      = 2.0;    // -2R across ALL symbols
const int    S1_DAILY_STOP_LOSSES = 2;      // or two losses, whichever first
const double S1_MAX_OPEN_RISK_R   = 3.0;    // Ch.15: 3R simultaneous open risk
const bool   S1_HALVE_IN_CROSSOVER= true;   // Ch.15 r5: DST crossover weeks

// Ch.7 rule 11 frequency guardrails
const int    S1_MAX_TRADES_BLOCK  = 3;      // per Asia block (per day when 24/5)
const int    S1_MAX_CONSEC_LOSSES = 2;      // per symbol

// Gate 1 - news
const int    S1_NEWS_WINDOW_MIN   = 15;     // +/- minutes around a red-folder event

// Gate 2 - Sydney session (Ch.15)
const int    S1_ASIA_START_MIN    = 11*60+30;   // 11:30
const int    S1_ASIA_END_MIN      = 16*60+30;   // 16:30, no new entries after
const int    S1_HARD_FLAT_MIN     = 16*60+45;   // 16:45, unconditional

// Gate 3 - Ch.3 regime card
const double S1_ADX15_MAX         = 20.0;
const double S1_CHOP15_MIN        = 61.8;
const double S1_ADX5_MAX          = 25.0;
const int    S1_ADX_RISE_LOOKBACK = 3;
const double S1_ADX_RISE_THRESH   = 3.0;
const int    S1_MIN_BARS_ADX      = 100;    // spec s7.2 warm-up

// Gate 4 - band walk
const int    S1_BANDWALK_LOOKBACK = 6;
const int    S1_BANDWALK_MAX_OUT  = 2;      // 3+ closes outside = veto

// Gates 5/6 - stretch and rejection
const double S1_BAND_MULT         = 2.0;    // the stretch band
const double S1_RUNNER_BAND_MULT  = 1.0;    // runner target
const double S1_PIN_WICK_RATIO    = 2.0;
const double S1_PIN_CLOSE_POS     = 0.66;

// Gate 7 - volume
const int    S1_VOL_MA_PERIOD     = 20;
const double S1_MAX_RVOL          = 1.2;

// Gate 8 - stop
const int    S1_ATR_PERIOD        = 14;
const double S1_BAND_OFFSET_ATR   = 0.3;
const double S1_MIN_STOP_ATR      = 0.8;
const int    S1_MIN_BARS_ATR      = 50;

// Management - Ch.7 rules 8-10
const double S1_TP1_FRACTION      = 0.75;
const bool   S1_BREAKEVEN_AFTER   = true;
const int    S1_RUNNER_STALL_BARS = 6;
const int    S1_TIME_STOP_BARS    = 10;

// Journal
const string S1_JOURNAL_DIR       = "S1_Journal";
const bool   S1_JOURNAL_NO_TRADES = true;   // D7: log no-trades too

//====================================================================
//  TYPES
//====================================================================
struct GateResult
{
   int              id;
   string           name;
   ENUM_GATE_STATUS status;
   string           reason;
   string           observed;     // "k=v; k=v" - the numbers the gate actually saw
};

struct SetupPlan
{
   bool   valid;
   int    dir;            // +1 LONG fade, -1 SHORT fade
   double entry;
   double stop;
   double tp1;            // VWAP
   double runnerTP;       // opposite 1SD
   double stopDistance;
   double lots;
   double lotsTP1;
   double lotsRunner;
   double riskMoney;
   double actualRisk;
   double riskPctUsed;
   string rejectionType;
   double adx5;
   double adx15;
   double chop15;
   double atr;
   double rvol;
   double distanceToVWAPinR;
};

//====================================================================
//  GLOBALS
//====================================================================
CTrade   trade;

int      hADX5  = INVALID_HANDLE;
int      hADX15 = INVALID_HANDLE;
int      hATR5  = INVALID_HANDLE;
int      hTR15  = INVALID_HANDLE;      // ATR(1) on M15 == true range, used by CHOP

datetime g_lastBarTime      = 0;
bool     g_tradingPermitted = false;   // set by startup validation
bool     g_hedging          = false;   // account margin mode
string   g_volumeKind       = "TICK";

// --- VWAP session state (recomputed each closed M5 bar) -----------
bool     g_vwapValid  = false;
double   g_vwap       = 0.0;
double   g_sd         = 0.0;
double   g_upper2     = 0.0, g_lower2 = 0.0;
double   g_upper1     = 0.0, g_lower1 = 0.0;
datetime g_anchorTime = 0;
int      g_anchorShift= 0;

// per-bar band history for the band-walk gate (index 1..N = bar shift)
double   g_histUpper2[64];
double   g_histLower2[64];
bool     g_histValid = false;

// --- open trade bookkeeping ---------------------------------------
bool     g_tradeOpen    = false;
ulong    g_posTP1       = 0;
ulong    g_posRunner    = 0;
double   g_entryPrice   = 0.0;
double   g_stopPrice    = 0.0;
double   g_riskMoney    = 0.0;
int      g_dir          = 0;
datetime g_entryTime    = 0;
int      g_barsInTrade  = 0;
int      g_stallBars    = 0;
bool     g_tp1Done      = false;

// --- clock / drift --------------------------------------------------
int      g_serverUTCOffsetSec = 0;
datetime g_lastHourlyCheck    = 0;

// --- journal --------------------------------------------------------
string   g_journalFile = "";
int      g_evalSeq     = 0;

//====================================================================
//  GLOBAL-VARIABLE STATE KEYS
//  Shared (all instances):  S1G_*    Per-symbol: S1S_<symbol>_*
//====================================================================
string GKey(const string k) { return "S1G_" + k; }
string SKey(const string k) { return "S1S_" + _Symbol + "_" + k; }

double GVGet(const string name, const double def)
{
   if(GlobalVariableCheck(name)) return GlobalVariableGet(name);
   return def;
}
void GVSet(const string name, const double v)
{
   GlobalVariableSet(name, v);
   GlobalVariablesFlush();          // crash-safety: the daily stop must survive a kill
}

//====================================================================
//  INIT
//====================================================================
int OnInit()
{
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(S1_SLIPPAGE_POINTS);
   trade.SetTypeFillingBySymbol(_Symbol);

   //--- indicator handles
   hADX5  = iADX(_Symbol, PERIOD_M5,  14);
   hADX15 = iADX(_Symbol, PERIOD_M15, 14);
   hATR5  = iATR(_Symbol, PERIOD_M5,  S1_ATR_PERIOD);
   hTR15  = iATR(_Symbol, PERIOD_M15, 1);

   if(hADX5 == INVALID_HANDLE || hADX15 == INVALID_HANDLE ||
      hATR5 == INVALID_HANDLE || hTR15  == INVALID_HANDLE)
   {
      Print("S1 FATAL: indicator handles could not be created");
      return INIT_FAILED;
   }

   //--- startup validation and reconciliation (spec s13.5, s14.1)
   g_tradingPermitted = StartupValidate() && Reconcile();

   RollTradingDay();
   OpenJournalForToday();

   string mode = InpExecute ? "LIVE EXECUTION" : "SHADOW MODE (no orders)";
   PrintFormat("S1 init | %s | %s | risk %.2f%% | server %s -> Sydney %s (GMT%+d) | anchor %s | %s",
               _Symbol, mode, EffectiveRiskPct(),
               TimeToString(TimeCurrent(), TIME_MINUTES),
               TimeToString(SydneyNow(), TIME_DATE|TIME_MINUTES),
               InpBrokerGMTOffset,
               (InpVWAPAnchor == ANCHOR_BROKER_DAY ? "broker-day" : "Sydney-fixed"),
               (g_tradingPermitted ? "validated" : "TRADING BLOCKED - see log"));

   // Any relaxed gate is announced loudly. A quietly weakened filter is the
   // failure mode spec s19 says has no technical fix - so at minimum it is loud.
   if(!InpUseNewsFilter)
      Print("S1 RULE CHANGE: news filter OFF - gate 1 not applied. "
            "Entries can land inside red-folder releases.");
   if(!InpUseSessionFilter)
      Print("S1 RULE CHANGE: session filter OFF - trading 24/5, no Asia block, "
            "no 16:45 hard flat. Ch.7 restricts S1 to the Asian rotation.");

   Notify(StringFormat("S1 started on %s (%s). Day state %.2fR, %d losses.%s%s%s",
          _Symbol, mode, DayR(), DayLosses(),
          (g_tradingPermitted ? "" : " TRADING BLOCKED - startup validation failed."),
          (InpUseNewsFilter    ? "" : " NEWS FILTER OFF."),
          (InpUseSessionFilter ? "" : " SESSION FILTER OFF.")));

   if(_Period != PERIOD_M5)
      Print("S1 WARNING: strategy is defined on M5; this chart is ", EnumToString(_Period));

   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   IndicatorRelease(hADX5);
   IndicatorRelease(hADX15);
   IndicatorRelease(hATR5);
   IndicatorRelease(hTR15);
   GlobalVariablesFlush();
}

//--- spec s13.5 post-resolution validation ---------------------------
bool StartupValidate()
{
   bool ok = true;

   if(!MQLInfoInteger(MQL_TESTER))
   {
      if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
      { Print("S1 BLOCK: algo trading disabled in the terminal (Ctrl+O -> Expert Advisors)"); ok = false; }
      if(!MQLInfoInteger(MQL_TRADE_ALLOWED))
      { Print("S1 BLOCK: algo trading disabled for this EA"); ok = false; }
   }

   if(!SymbolSelect(_Symbol, true))
   { Print("S1 BLOCK: symbol not selectable in Market Watch"); ok = false; }

   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double volMin    = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double volStep   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

   if(tickValue <= 0 || tickSize <= 0 || volMin <= 0 || volStep <= 0)
   {
      PrintFormat("S1 BLOCK: bad contract spec (tickValue=%.6f tickSize=%.6f volMin=%.4f volStep=%.4f)",
                  tickValue, tickSize, volMin, volStep);
      ok = false;
   }

   long tradeMode = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_MODE);
   if(tradeMode != SYMBOL_TRADE_MODE_FULL)
   { Print("S1 BLOCK: symbol trade mode is not FULL (", tradeMode, ")"); ok = false; }

   int bars = Bars(_Symbol, PERIOD_M5);
   if(bars < 300)
   { Print("S1 BLOCK: only ", bars, " M5 bars available, need 300"); ok = false; }

   // account margin mode - the split-position runner needs hedging (spec s13.3)
   long marginMode = AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   g_hedging = (marginMode == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
   if(!g_hedging)
      Print("S1 DEGRADED: netting account detected. Falling back to a single position ",
            "with TP at VWAP and NO runner (spec s13.3).");

   // volume kind (spec s2.5): CFDs almost always report tick volume only
   g_volumeKind = "TICK";
   long rv[];
   ArraySetAsSeries(rv, true);
   if(CopyRealVolume(_Symbol, PERIOD_M5, 1, 20, rv) == 20)
   {
      long sum = 0;
      for(int i = 0; i < 20; i++) sum += rv[i];
      if(sum > 0) g_volumeKind = "REAL";
   }

   // clock drift baseline
   MeasureServerOffset();

   return ok;
}

//--- spec s14.1 startup reconciliation -------------------------------
bool Reconcile()
{
   int found = 0, fixedStops = 0;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol)        continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic)       continue;

      found++;
      double sl = PositionGetDouble(POSITION_SL);

      // D4: a position without a resting broker-side stop is not allowed to exist.
      if(sl <= 0.0)
      {
         double atr = LastATR();
         double entry = PositionGetDouble(POSITION_PRICE_OPEN);
         long   type  = PositionGetInteger(POSITION_TYPE);
         if(atr > 0)
         {
            double newSL = (type == POSITION_TYPE_BUY) ? entry - S1_MIN_STOP_ATR * atr
                                                       : entry + S1_MIN_STOP_ATR * atr;
            if(trade.PositionModify(tk, NormalizeDouble(newSL, _Digits),
                                    PositionGetDouble(POSITION_TP)))
            { fixedStops++; }
            else
            { Print("S1 RECONCILE: could not attach a stop to #", tk, " - closing it");
              trade.PositionClose(tk); }
         }
         else
         { Print("S1 RECONCILE: no ATR to size a stop for #", tk, " - closing it");
           trade.PositionClose(tk); }
      }

      // adopt state so management continues
      if(!g_tradeOpen)
      {
         g_tradeOpen  = true;
         g_entryPrice = PositionGetDouble(POSITION_PRICE_OPEN);
         g_stopPrice  = PositionGetDouble(POSITION_SL);
         g_dir        = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
         g_entryTime  = (datetime)PositionGetInteger(POSITION_TIME);
         double lots  = PositionGetDouble(POSITION_VOLUME);
         g_riskMoney  = MoneyAtRisk(lots, MathAbs(g_entryPrice - g_stopPrice));
      }
      if(PositionGetDouble(POSITION_TP) > 0 && g_posTP1 == 0) g_posTP1 = tk;
      else if(g_posRunner == 0)                               g_posRunner = tk;
   }

   PrintFormat("S1 reconcile: %d position(s), %d stop(s) attached, day %.2fR / %d losses, halted=%s",
               found, fixedStops, DayR(), DayLosses(), (IsHalted() ? "YES" : "no"));
   return true;
}

//====================================================================
//  MAIN LOOP
//====================================================================
void OnTick()
{
   RollTradingDay();

   // Hard flat is a scheduled duty that never consults strategy logic (spec s14.2)
   if(IsPastHardFlat() && HasOurPositions())
   {
      HardFlat("16:45 Sydney hard flat");
      return;
   }

   DetectTradeClosed();

   if(TimeCurrent() - g_lastHourlyCheck > 3600)
   {
      g_lastHourlyCheck = TimeCurrent();
      CheckClockDrift();
   }

   bool newBar = IsNewBar();

   if(g_tradeOpen)
   {
      ManageTrade(newBar);
      return;                       // gate 9 forbids a second position on this symbol anyway
   }

   if(!newBar) return;              // D2: closed candles only

   ComputeVWAPBands();

   // D1/D7: evaluate BOTH directions every bar and journal both
   EvaluateDirection(+1);
   if(!g_tradeOpen) EvaluateDirection(-1);
}

bool IsNewBar()
{
   datetime t = iTime(_Symbol, _Period, 0);
   if(t == 0 || t == g_lastBarTime) return false;
   g_lastBarTime = t;
   return true;
}

//====================================================================
//  EVALUATION - the nine gates, in order
//====================================================================
void EvaluateDirection(const int dir)
{
   GateResult g[9];
   SetupPlan  plan;
   ZeroPlan(plan);
   plan.dir = dir;

   bool vetoed = false;

   for(int i = 0; i < 9; i++)
   {
      if(vetoed) { g[i] = MakeNA(i + 1, GateName(i + 1)); continue; }

      switch(i + 1)
      {
         case 1: g[0] = Gate1_NewsClear();              break;
         case 2: g[1] = Gate2_SessionWindow();          break;
         case 3: g[2] = Gate3_Regime(plan);             break;
         case 4: g[3] = Gate4_BandWalkVeto(dir);        break;
         case 5: g[4] = Gate5_Stretch(dir);             break;
         case 6: g[5] = Gate6_RejectionTrigger(dir, plan);   break;
         case 7: g[6] = Gate7_VolumeVeto(plan);         break;
         case 8: g[7] = Gate8_StopValid(dir, plan);     break;
         case 9: g[8] = Gate9_RiskBudget(plan);         break;
      }

      // VETO short-circuits; FAIL keeps evaluating so the journal shows how close the rest were
      if(g[i].status == GATE_VETO) vetoed = true;
   }

   bool allowed = true;
   int  blocker = 0;
   for(int i = 0; i < 9; i++)
   {
      if(g[i].status == GATE_FAIL || g[i].status == GATE_VETO)
      {
         allowed = false;
         if(blocker == 0) blocker = g[i].id;
      }
   }

   if(InpJournalEnabled && (allowed || S1_JOURNAL_NO_TRADES))
      JournalEvaluation(dir, g, allowed, blocker, plan);

   if(!allowed)
   {
      // Log whenever the blocking gate CHANGES. Printing only the late gates
      // made a run blocked at gate 1 or 2 look identical to an EA doing nothing,
      // which is exactly the ambiguity that wastes a backtest.
      static int lastBlockerLong  = -1;
      static int lastBlockerShort = -1;
      int prev = (dir > 0) ? lastBlockerLong : lastBlockerShort;

      if(blocker != prev)
      {
         if(dir > 0) lastBlockerLong = blocker; else lastBlockerShort = blocker;
         if(InpVerboseLog)
            PrintFormat("S1 %s %s: blocked at gate %d %s - %s",
                        _Symbol, DirName(dir), blocker, GateName(blocker),
                        GateReasonById(g, blocker));
      }
      return;
   }

   // D1 satisfied: every gate PASS or NA.
   PrintFormat("S1 %s %s: ALL 9 GATES PASS | entry %.*f stop %.*f TP1(VWAP) %.*f runner %.*f | %.2f lots | %.2fR to VWAP",
               _Symbol, DirName(dir), _Digits, plan.entry, _Digits, plan.stop,
               _Digits, plan.tp1, _Digits, plan.runnerTP, plan.lots, plan.distanceToVWAPinR);

   if(InpExecute) ExecutePlan(plan, g);
   else           ShadowEntry(plan);
}

//--- Gate 1 -----------------------------------------------------------
GateResult Gate1_NewsClear()
{
   GateResult r; r.id = 1; r.name = "news_clear"; r.observed = "";

   // Operator has switched the filter off. This is a rule change, not a bug:
   // the gate reports NA so the journal shows plainly that it was not applied.
   if(!InpUseNewsFilter)
   {
      r.status = GATE_NA;
      r.reason = "news filter OFF (operator override)";
      r.observed = "news_filter=OFF";
      return r;
   }

   string reason = "";
   int    verdict = NewsVerdict(reason);      // +1 clear, 0 blocked, -1 unusable

   if(verdict < 0)
   {
      r.status = GATE_FAIL;                   // D3: unknown equals FAIL, never PASS
      r.reason = "calendar unusable: " + reason;
      r.observed = "calendar=UNAVAILABLE";
      return r;
   }
   if(verdict == 0)
   {
      r.status = GATE_VETO;
      r.reason = reason;
      r.observed = "window_min=" + IntegerToString(S1_NEWS_WINDOW_MIN);
      return r;
   }

   r.status = GATE_PASS;
   r.reason = "no red-folder event within " + IntegerToString(S1_NEWS_WINDOW_MIN) + " min";
   r.observed = "window_min=" + IntegerToString(S1_NEWS_WINDOW_MIN);
   return r;
}

// +1 clear, 0 blocked by a high-impact event, -1 calendar unusable.
// An empty result is NEVER read as "no news": we first prove the calendar
// actually returns data over a wide window (spec s9.1).
int NewsVerdict(string &reason)
{
   datetime now = TimeCurrent();
   // Derived from the symbol: gold, the US indices and crypto are all
   // dollar-driven, which is every symbol on the S1 list (spec s9.3).
   string currencies = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);
   if(StringLen(currencies) == 0) currencies = "USD";

   string cur[];
   int n = StringSplit(currencies, ',', cur);
   if(n <= 0) { reason = "no currencies configured"; return -1; }

   bool anyData = false;

   for(int c = 0; c < n; c++)
   {
      string code = cur[c];
      StringTrimLeft(code); StringTrimRight(code);
      if(StringLen(code) == 0) continue;

      // liveness probe: does this calendar return anything at all this week?
      MqlCalendarValue wide[];
      int wideCount = CalendarValueHistory(wide, now - 3 * 86400, now + 4 * 86400, NULL, code);
      if(wideCount > 0) anyData = true;

      MqlCalendarValue near[];
      int nearCount = CalendarValueHistory(near, now - S1_NEWS_WINDOW_MIN * 60,
                                                 now + S1_NEWS_WINDOW_MIN * 60, NULL, code);
      for(int i = 0; i < nearCount; i++)
      {
         MqlCalendarEvent ev;
         if(!CalendarEventById(near[i].event_id, ev)) continue;
         if(ev.importance != CALENDAR_IMPORTANCE_HIGH) continue;    // "High" == red folder
         if(ev.type == CALENDAR_TYPE_HOLIDAY)          continue;    // informational only
         reason = StringFormat("red-folder %s event '%s' at %s", code, ev.name,
                               TimeToString(near[i].time, TIME_MINUTES));
         return 0;
      }
   }

   if(!anyData)
   {
      reason = "calendar returned no events over a 7-day window (feed unavailable or empty)";
      return -1;
   }
   return 1;
}

//--- Gate 2 -----------------------------------------------------------
GateResult Gate2_SessionWindow()
{
   GateResult r; r.id = 2; r.name = "session_window";

   datetime syd = SydneyNow();
   MqlDateTime s; TimeToStruct(syd, s);
   int mins = s.hour * 60 + s.min;

   r.observed = StringFormat("sydney=%02d:%02d; dow=%d; crossover=%s",
                             s.hour, s.min, s.day_of_week,
                             (IsDSTCrossoverWeek() ? "true" : "false"));

   // Operator has switched the filter off: 24/5 trading, no hard flat.
   // Reported as NA so the journal shows the gate was not applied.
   if(!InpUseSessionFilter)
   {
      if(s.day_of_week == 0 || s.day_of_week == 6)
      { r.status = GATE_VETO; r.reason = "weekend - market closed"; return r; }

      r.status = GATE_NA;
      r.reason = "session filter OFF (operator override) - trading 24/5";
      r.observed = r.observed + "; session_filter=OFF";
      return r;
   }

   if(s.day_of_week == 0 || s.day_of_week == 6)
   { r.status = GATE_VETO; r.reason = "weekend"; return r; }

   // banned windows (Ch.7 / spec s5.2)
   if(s.hour >= 7 && s.hour < 9)
   { r.status = GATE_VETO; r.reason = "rollover dead zone 07:00-09:00"; return r; }
   if(mins >= 17 * 60 && mins < 17 * 60 + 30)
   { r.status = GATE_VETO; r.reason = "first 30 min of London"; return r; }
   if(mins >= 23 * 60 + 30)          // NY cash open 23:30 Sydney, runs to midnight
   { r.status = GATE_VETO; r.reason = "first 30 min of New York"; return r; }

   if(mins < S1_ASIA_START_MIN)
   { r.status = GATE_VETO; r.reason = "before the Asia block"; return r; }
   if(mins >= S1_ASIA_END_MIN)
   { r.status = GATE_VETO; r.reason = "after the Asia block - no new entries"; return r; }

   r.status = GATE_PASS;
   r.reason = "inside the Asia block 11:30-16:30 Sydney";
   return r;
}

//--- Gate 3 -----------------------------------------------------------
GateResult Gate3_Regime(SetupPlan &plan)
{
   GateResult r; r.id = 3; r.name = "regime";

   if(Bars(_Symbol, PERIOD_M5) < S1_MIN_BARS_ADX ||
      Bars(_Symbol, PERIOD_M15) < S1_MIN_BARS_ADX)
   {
      r.status = GATE_FAIL;
      r.reason = "warm-up: fewer than " + IntegerToString(S1_MIN_BARS_ADX) + " closed bars";
      r.observed = "bars_m5=" + IntegerToString(Bars(_Symbol, PERIOD_M5));
      return r;
   }

   double adx5[], adx15[];
   ArraySetAsSeries(adx5, true);
   ArraySetAsSeries(adx15, true);

   int need5 = S1_ADX_RISE_LOOKBACK + 1;
   if(CopyBuffer(hADX5, 0, 1, need5, adx5) < need5 ||
      CopyBuffer(hADX15, 0, 1, 1, adx15) < 1)
   {
      r.status = GATE_FAIL; r.reason = "ADX unavailable (D3)"; r.observed = "";
      return r;
   }

   double chop15 = ChoppinessM15(14);

   plan.adx5   = adx5[0];
   plan.adx15  = adx15[0];
   plan.chop15 = chop15;

   r.observed = StringFormat("adx5=%.2f; adx5_prev=%.2f; adx15=%.2f; chop15=%.2f",
                             adx5[0], adx5[S1_ADX_RISE_LOOKBACK], adx15[0], chop15);

   if(!MathIsValidNumber(adx5[0]) || !MathIsValidNumber(adx15[0]) || chop15 <= 0.0)
   { r.status = GATE_FAIL; r.reason = "NaN indicator value (D3)"; return r; }

   // Regime Card, 15m (Ch.3 two-vote rule). Anything not cleanly RANGE is a veto.
   bool rangeVote = (adx15[0] < S1_ADX15_MAX) && (chop15 > S1_CHOP15_MIN);
   if(!rangeVote)
   {
      r.status = GATE_VETO;
      r.reason = StringFormat("M15 card not RANGE (adx15 %.1f, chop15 %.1f) - S1 not licensed",
                              adx15[0], chop15);
      return r;
   }

   // Separate 5m check - a different threshold on a different timeframe (spec s8)
   if(adx5[0] >= S1_ADX5_MAX)
   { r.status = GATE_VETO;
     r.reason = StringFormat("M5 ADX %.1f >= %.1f", adx5[0], S1_ADX5_MAX); return r; }

   if(adx5[0] > adx5[S1_ADX_RISE_LOOKBACK] + S1_ADX_RISE_THRESH)
   { r.status = GATE_VETO;
     r.reason = StringFormat("M5 ADX rising steeply (%.1f -> %.1f)",
                             adx5[S1_ADX_RISE_LOOKBACK], adx5[0]); return r; }

   r.status = GATE_PASS;
   r.reason = "confirmed range on M15, M5 ADX calm";
   return r;
}

//--- Gate 4 -----------------------------------------------------------
GateResult Gate4_BandWalkVeto(const int dir)
{
   GateResult r; r.id = 4; r.name = "band_walk_veto";

   if(!g_vwapValid || !g_histValid)
   { r.status = GATE_FAIL; r.reason = "VWAP bands unavailable (D3)"; r.observed = ""; return r; }

   int outside = 0;
   for(int i = 1; i <= S1_BANDWALK_LOOKBACK && i < 64; i++)
   {
      double c = iClose(_Symbol, _Period, i);
      if(c <= 0) continue;
      if(g_histUpper2[i] <= 0 || g_histLower2[i] <= 0) continue;
      if(dir > 0 && c < g_histLower2[i]) outside++;
      if(dir < 0 && c > g_histUpper2[i]) outside++;
   }

   r.observed = StringFormat("closes_outside=%d; lookback=%d", outside, S1_BANDWALK_LOOKBACK);

   if(outside > S1_BANDWALK_MAX_OUT)
   {
      r.status = GATE_VETO;
      r.reason = StringFormat("band walk: %d of last %d closes outside the 2SD band",
                              outside, S1_BANDWALK_LOOKBACK);
      return r;
   }
   r.status = GATE_PASS;
   r.reason = StringFormat("%d of %d closes outside - no band walk", outside, S1_BANDWALK_LOOKBACK);
   return r;
}

//--- Gate 5 -----------------------------------------------------------
GateResult Gate5_Stretch(const int dir)
{
   GateResult r; r.id = 5; r.name = "stretch";

   if(!g_vwapValid)
   { r.status = GATE_FAIL; r.reason = "VWAP bands unavailable (D3)"; r.observed = ""; return r; }

   double hi = iHigh(_Symbol, _Period, 1);
   double lo = iLow (_Symbol, _Period, 1);

   r.observed = StringFormat("low=%.*f; high=%.*f; lower2sd=%.*f; upper2sd=%.*f",
                             _Digits, lo, _Digits, hi, _Digits, g_lower2, _Digits, g_upper2);

   // No tolerance parameter. A touch or a pierce qualifies; "almost" does not.
   bool hit = (dir > 0) ? (lo <= g_lower2) : (hi >= g_upper2);

   if(!hit)
   { r.status = GATE_FAIL; r.reason = "price not at or through the 2SD band"; return r; }

   r.status = GATE_PASS;
   r.reason = (dir > 0) ? "low touched/pierced -2SD" : "high touched/pierced +2SD";
   return r;
}

//--- Gate 6 -----------------------------------------------------------
GateResult Gate6_RejectionTrigger(const int dir, SetupPlan &plan)
{
   GateResult r; r.id = 6; r.name = "rejection_trigger";

   double o  = iOpen (_Symbol, _Period, 1);
   double h  = iHigh (_Symbol, _Period, 1);
   double l  = iLow  (_Symbol, _Period, 1);
   double c  = iClose(_Symbol, _Period, 1);
   double po = iOpen (_Symbol, _Period, 2);
   double pc = iClose(_Symbol, _Period, 2);

   double range = h - l;
   double body  = MathAbs(c - o);
   double pbody = MathAbs(pc - po);

   r.observed = StringFormat("body=%.*f; range=%.*f; upper_wick=%.*f; lower_wick=%.*f",
                             _Digits, body, _Digits, range,
                             _Digits, h - MathMax(o, c), _Digits, MathMin(o, c) - l);

   if(range <= 0.0)
   { r.status = GATE_FAIL; r.reason = "zero-range bar"; return r; }

   bool isPin = false, isEngulf = false;

   if(dir > 0)
   {
      double lowerWick = MathMin(o, c) - l;
      bool   backInside = (c > g_lower2);

      isPin = backInside
              && (body > 0.0)
              && (lowerWick >= S1_PIN_WICK_RATIO * body)
              && (c >= l + S1_PIN_CLOSE_POS * range);

      isEngulf = backInside
                 && (c > o)
                 && (body >= pbody)
                 && (c >= po) && (o <= pc);
   }
   else
   {
      double upperWick = h - MathMax(o, c);
      bool   backInside = (c < g_upper2);

      isPin = backInside
              && (body > 0.0)
              && (upperWick >= S1_PIN_WICK_RATIO * body)
              && (c <= h - S1_PIN_CLOSE_POS * range);

      isEngulf = backInside
                 && (c < o)
                 && (body >= pbody)
                 && (c <= po) && (o >= pc);
   }

   if(!isPin && !isEngulf)
   {
      r.status = GATE_FAIL;
      r.reason = "no closed rejection candle back inside the band (doji not accepted)";
      return r;
   }

   plan.rejectionType = isPin ? "pin" : "engulfing";
   r.status = GATE_PASS;
   r.reason = "rejection candle: " + plan.rejectionType;
   r.observed = r.observed + "; type=" + plan.rejectionType;
   return r;
}

//--- Gate 7 -----------------------------------------------------------
GateResult Gate7_VolumeVeto(SetupPlan &plan)
{
   GateResult r; r.id = 7; r.name = "volume_veto";

   long v[];
   ArraySetAsSeries(v, true);
   int need = S1_VOL_MA_PERIOD + 1;
   if(CopyTickVolume(_Symbol, _Period, 1, need, v) < need)
   { r.status = GATE_FAIL; r.reason = "volume history unavailable (D3)"; r.observed = ""; return r; }

   double ma = 0.0;
   for(int i = 1; i <= S1_VOL_MA_PERIOD; i++) ma += (double)v[i];
   ma /= (double)S1_VOL_MA_PERIOD;

   if(ma <= 0.0 || !MathIsValidNumber(ma))
   {
      r.status = GATE_FAIL;                       // zero MA is FAIL, not PASS
      r.reason = "volume MA is zero or NaN (D3)";
      r.observed = "vol_kind=" + g_volumeKind;
      return r;
   }

   double rvol = (double)v[0] / ma;
   plan.rvol = rvol;

   r.observed = StringFormat("rvol=%.3f; vol=%d; vol_ma20=%.1f; vol_kind=%s",
                             rvol, (int)v[0], ma, g_volumeKind);

   if(rvol > S1_MAX_RVOL)
   {
      r.status = GATE_VETO;
      r.reason = StringFormat("volume surge into the band (RVOL %.2f > %.2f) - initiative, not exhaustion",
                              rvol, S1_MAX_RVOL);
      return r;
   }

   r.status = GATE_PASS;
   r.reason = StringFormat("push on flat/declining volume (RVOL %.2f)", rvol);
   return r;
}

//--- Gate 8 -----------------------------------------------------------
GateResult Gate8_StopValid(const int dir, SetupPlan &plan)
{
   GateResult r; r.id = 8; r.name = "stop_valid";

   if(Bars(_Symbol, PERIOD_M5) < S1_MIN_BARS_ATR)
   { r.status = GATE_FAIL; r.reason = "ATR warm-up incomplete"; r.observed = ""; return r; }

   double atr = LastATR();
   if(atr <= 0.0 || !MathIsValidNumber(atr))
   { r.status = GATE_FAIL; r.reason = "ATR unavailable (D3)"; r.observed = ""; return r; }
   plan.atr = atr;

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double spread = ask - bid;

   // Spread blowout guard (spec s19) - gold's thin Asian spread is the named hazard
   if(spread > InpMaxSpreadATRMult * atr)
   {
      r.status = GATE_FAIL;
      r.reason = StringFormat("spread %.*f exceeds %.2f x ATR", _Digits, spread, InpMaxSpreadATRMult);
      r.observed = StringFormat("spread=%.*f; atr=%.*f", _Digits, spread, _Digits, atr);
      return r;
   }

   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double buffer   = spread + tickSize;          // one spread plus one tick, from live symbol info

   double entry = (dir > 0) ? ask : bid;
   double wickStop, bandStop, stop;

   if(dir > 0)
   {
      wickStop = iLow(_Symbol, _Period, 1) - buffer;
      bandStop = g_lower2 - S1_BAND_OFFSET_ATR * atr;
      // Book Ch.7 r7: whichever is FURTHER  (for a long, the LOWER price)
      // Spec s11 pseudocode literally says max() - selectable for comparison
      stop = (InpStopRule == STOP_BOOK_FURTHER) ? MathMin(wickStop, bandStop)
                                                : MathMax(wickStop, bandStop);
   }
   else
   {
      wickStop = iHigh(_Symbol, _Period, 1) + buffer;
      bandStop = g_upper2 + S1_BAND_OFFSET_ATR * atr;
      stop = (InpStopRule == STOP_BOOK_FURTHER) ? MathMax(wickStop, bandStop)
                                                : MathMin(wickStop, bandStop);
   }

   stop = NormalizeDouble(stop, _Digits);
   double distance = MathAbs(entry - stop);

   r.observed = StringFormat("stop=%.*f; distance=%.*f; atr=%.*f; min_required=%.*f; rule=%s",
                             _Digits, stop, _Digits, distance, _Digits, atr,
                             _Digits, S1_MIN_STOP_ATR * atr,
                             (InpStopRule == STOP_BOOK_FURTHER ? "BOOK_FURTHER" : "SPEC_MAX"));

   if(distance < S1_MIN_STOP_ATR * atr)
   {
      r.status = GATE_FAIL;
      r.reason = StringFormat("stop inside the noise: %.*f < %.2f x ATR",
                              _Digits, distance, S1_MIN_STOP_ATR);
      return r;
   }

   long stopsLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   if(distance <= stopsLevel * _Point)
   { r.status = GATE_FAIL; r.reason = "stop closer than the broker stops level"; return r; }

   // TP1 is VWAP; it must be a real target on the correct side
   double tp1 = g_vwap;
   bool tpOk = (dir > 0) ? (tp1 > entry + stopsLevel * _Point)
                         : (tp1 < entry - stopsLevel * _Point);
   if(!tpOk)
   { r.status = GATE_FAIL; r.reason = "VWAP target already crossed or inside stops level"; return r; }

   plan.entry        = entry;
   plan.stop         = stop;
   plan.stopDistance = distance;
   plan.tp1          = tp1;
   plan.runnerTP     = (dir > 0) ? g_upper1 : g_lower1;
   plan.distanceToVWAPinR = MathAbs(tp1 - entry) / distance;

   r.status = GATE_PASS;
   r.reason = StringFormat("stop %.*f (%.2f x ATR), VWAP %.2fR away",
                           _Digits, stop, distance / atr, plan.distanceToVWAPinR);
   return r;
}

//--- Gate 9 -----------------------------------------------------------
GateResult Gate9_RiskBudget(SetupPlan &plan)
{
   GateResult r; r.id = 9; r.name = "risk_budget";

   double dayR    = DayR();
   int    dayL    = DayLosses();
   int    sessN   = (int)GVGet(SKey("sessTrades"), 0);
   int    consecL = (int)GVGet(SKey("consecLosses"), 0);

   r.observed = StringFormat("day_r=%.2f; day_losses=%d; session_trades=%d; consec_losses=%d; open_risk_r=%.2f",
                             dayR, dayL, sessN, consecL, OpenRiskInR());

   if(IsHalted())
   { r.status = GATE_VETO; r.reason = "daily stop already triggered today"; return r; }

   if(dayR <= -S1_DAILY_STOP_R)
   { r.status = GATE_VETO; r.reason = StringFormat("daily stop: %.2fR", dayR); SetHalted("dayR"); return r; }

   if(dayL >= S1_DAILY_STOP_LOSSES)
   { r.status = GATE_VETO; r.reason = StringFormat("daily stop: %d losses", dayL); SetHalted("losses"); return r; }

   if(sessN >= S1_MAX_TRADES_BLOCK)
   { r.status = GATE_VETO;
     r.reason = StringFormat("%s cap: %d S1 trades taken",
                             (InpUseSessionFilter ? "session" : "daily"), sessN);
     return r; }

   if(consecL >= S1_MAX_CONSEC_LOSSES)
   { r.status = GATE_VETO; r.reason = StringFormat("%d consecutive losses on %s today", consecL, _Symbol); return r; }

   if(HasOurPositions())
   { r.status = GATE_VETO; r.reason = "a position on this symbol is already open"; return r; }

   if(!g_tradingPermitted)
   { r.status = GATE_VETO; r.reason = "startup validation failed - trading blocked"; return r; }

   if(plan.stopDistance <= 0.0)
   { r.status = GATE_FAIL; r.reason = "no valid stop from gate 8 - cannot size"; return r; }

   // Sizing happens here so the 3R portfolio check can include this entry
   double riskPct = EffectiveRiskPct();
   plan.riskPctUsed = riskPct;

   double equity    = AccountInfoDouble(ACCOUNT_EQUITY);
   double riskMoney = equity * riskPct / 100.0;
   double oneR      = riskMoney;

   double lots = LotsFromStop(riskMoney, plan.stopDistance);
   if(lots <= 0.0)
   {
      r.status = GATE_FAIL;
      r.reason = "computed size below the broker minimum - no trade (spec s12.1)";
      return r;
   }

   double actualRisk = MoneyAtRisk(lots, plan.stopDistance);
   double thisTradeR = (oneR > 0) ? actualRisk / oneR : 0.0;

   if(OpenRiskInR() + thisTradeR > S1_MAX_OPEN_RISK_R)
   {
      r.status = GATE_VETO;
      r.reason = StringFormat("portfolio risk %.2fR + %.2fR would exceed the %.1fR ceiling",
                              OpenRiskInR(), thisTradeR, S1_MAX_OPEN_RISK_R);
      return r;
   }

   plan.lots       = lots;
   plan.riskMoney  = riskMoney;
   plan.actualRisk = actualRisk;
   SplitLots(lots, plan.lotsTP1, plan.lotsRunner);
   plan.valid = true;

   r.status = GATE_PASS;
   r.reason = StringFormat("%.2f lots, intended %.2f%% / actual %.2f%%",
                           lots, riskPct, (equity > 0 ? actualRisk / equity * 100.0 : 0.0));
   r.observed = r.observed + StringFormat("; lots=%.2f; risk_money=%.2f; actual_risk=%.2f",
                                          lots, riskMoney, actualRisk);
   return r;
}

//====================================================================
//  INDICATORS
//====================================================================

// Session VWAP with volume-weighted standard-deviation bands.
// Two-pass variance: the spec (s7.1) warns the one-pass form suffers
// catastrophic cancellation on large-price instruments such as NAS100.
// At 5-minute resolution correctness beats speed, so two-pass it is.
void ComputeVWAPBands()
{
   g_vwapValid = false;
   g_histValid = false;
   ArrayInitialize(g_histUpper2, 0.0);
   ArrayInitialize(g_histLower2, 0.0);

   g_anchorTime  = SessionAnchor();
   int startShift = iBarShift(_Symbol, _Period, g_anchorTime, false);
   if(startShift < 1)    startShift = 1;
   if(startShift > 2000) startShift = 2000;
   g_anchorShift = startShift;

   int histNeeded = MathMin(S1_BANDWALK_LOOKBACK, 63);

   // Walk forward from the anchor; snapshot the bands at each of the
   // recent bars so gate 4 compares each close against the band as it
   // stood on that bar, not against today's final band.
   double sumV = 0.0, sumPV = 0.0;
   double tps[]; double vols[];
   int    count = startShift;                 // bars from startShift down to 1
   if(count < 1) return;

   ArrayResize(tps,  count);
   ArrayResize(vols, count);

   int idx = 0;
   for(int i = startShift; i >= 1; i--, idx++)
   {
      double h = iHigh (_Symbol, _Period, i);
      double l = iLow  (_Symbol, _Period, i);
      double c = iClose(_Symbol, _Period, i);
      double v = (double)iTickVolume(_Symbol, _Period, i);
      if(c <= 0.0) { tps[idx] = 0.0; vols[idx] = 0.0; continue; }
      if(v <= 0.0) v = 1.0;

      tps[idx]  = (h + l + c) / 3.0;
      vols[idx] = v;
      sumV  += v;
      sumPV += v * tps[idx];

      int shift = i;
      if(shift <= histNeeded && sumV > 0.0)
      {
         double vw = sumPV / sumV;
         double acc = 0.0;
         for(int k = 0; k <= idx; k++)
         {
            double d = tps[k] - vw;
            acc += vols[k] * d * d;
         }
         double sd = (acc > 0.0) ? MathSqrt(acc / sumV) : 0.0;
         g_histUpper2[shift] = vw + S1_BAND_MULT * sd;
         g_histLower2[shift] = vw - S1_BAND_MULT * sd;
      }
   }

   if(sumV <= 0.0) return;

   g_vwap = sumPV / sumV;

   double acc = 0.0;
   for(int k = 0; k < count; k++)
   {
      if(vols[k] <= 0.0) continue;
      double d = tps[k] - g_vwap;
      acc += vols[k] * d * d;
   }
   double variance = acc / sumV;
   if(variance < 0.0) variance = 0.0;          // clamp, per spec s7.1
   g_sd = MathSqrt(variance);
   if(g_sd <= 0.0) return;

   g_upper1 = g_vwap + S1_RUNNER_BAND_MULT * g_sd;
   g_lower1 = g_vwap - S1_RUNNER_BAND_MULT * g_sd;
   g_upper2 = g_vwap + S1_BAND_MULT * g_sd;
   g_lower2 = g_vwap - S1_BAND_MULT * g_sd;

   g_vwapValid = true;
   g_histValid = true;
}

datetime SessionAnchor()
{
   if(InpVWAPAnchor == ANCHOR_BROKER_DAY)
   {
      datetime d = iTime(_Symbol, PERIOD_D1, 0);
      if(d > 0) return d;
   }

   // Fixed Sydney wall-clock anchor, expressed back in server time
   datetime syd = SydneyNow();
   MqlDateTime s; TimeToStruct(syd, s);
   s.hour = InpAnchorSydneyHour; s.min = 0; s.sec = 0;
   datetime anchorSydney = StructToTime(s);
   if(anchorSydney > syd) anchorSydney -= 86400;
   return anchorSydney - SydneyOffsetSeconds();
}

// CHOP = 100 * log10( sum(TR,n) / (HH(n) - LL(n)) ) / log10(n)
double ChoppinessM15(const int n)
{
   double tr[];
   ArraySetAsSeries(tr, true);
   if(CopyBuffer(hTR15, 0, 1, n, tr) < n) return 0.0;

   double sumTR = 0.0;
   for(int i = 0; i < n; i++)
   {
      if(!MathIsValidNumber(tr[i])) return 0.0;
      sumTR += tr[i];
   }
   if(sumTR <= 0.0) return 0.0;

   int hi = iHighest(_Symbol, PERIOD_M15, MODE_HIGH, n, 1);
   int lo = iLowest (_Symbol, PERIOD_M15, MODE_LOW,  n, 1);
   if(hi < 0 || lo < 0) return 0.0;

   double range = iHigh(_Symbol, PERIOD_M15, hi) - iLow(_Symbol, PERIOD_M15, lo);
   if(range <= 0.0) return 0.0;                 // never divide by zero

   return 100.0 * MathLog10(sumTR / range) / MathLog10((double)n);
}

double LastATR()
{
   double a[];
   ArraySetAsSeries(a, true);
   if(CopyBuffer(hATR5, 0, 1, 1, a) < 1) return 0.0;
   if(!MathIsValidNumber(a[0])) return 0.0;
   return a[0];
}

//====================================================================
//  CLOCK (Sydney, with Australian DST computed from the rules)
//====================================================================
datetime SydneyNow()
{
   return TimeCurrent() + SydneyOffsetSeconds();
}

// UTC is derived from the broker's own GMT offset rather than TimeGMT(),
// which is not reliably modelled in the Strategy Tester and silently
// returns server time there - shifting the whole trading window.
datetime UtcNow()
{
   return TimeCurrent() - InpBrokerGMTOffset * 3600;
}

int SydneyOffsetSeconds()
{
   datetime utc = UtcNow();
   int sydOffset = IsAEDT(utc) ? 11 * 3600 : 10 * 3600;   // AEDT / AEST
   return (int)(utc - TimeCurrent()) + sydOffset;
}

// AEDT runs from the first Sunday in October to the first Sunday in April.
// Both transitions occur at 16:00 UTC on the preceding Saturday.
bool IsAEDT(const datetime utc)
{
   MqlDateTime t; TimeToStruct(utc, t);
   datetime octT = DSTTransitionUTC(t.year, 10);
   datetime aprT = DSTTransitionUTC(t.year, 4);
   return (utc >= octT) || (utc < aprT);
}

datetime DSTTransitionUTC(const int year, const int month)
{
   int firstSunday = FirstSundayOfMonth(year, month);
   MqlDateTime t;
   t.year = year; t.mon = month; t.day = firstSunday;
   t.hour = 0; t.min = 0; t.sec = 0; t.day_of_week = 0; t.day_of_year = 0;
   datetime sundayMidnightUTC = StructToTime(t);
   return sundayMidnightUTC - 8 * 3600;    // 16:00 UTC on the Saturday before
}

int FirstSundayOfMonth(const int year, const int month)
{
   MqlDateTime t;
   t.year = year; t.mon = month; t.day = 1;
   t.hour = 0; t.min = 0; t.sec = 0; t.day_of_week = 0; t.day_of_year = 0;
   datetime first = StructToTime(t);
   MqlDateTime f; TimeToStruct(first, f);
   int dow = f.day_of_week;                // 0 = Sunday
   return (dow == 0) ? 1 : (8 - dow);
}

// The seven days following either transition (Ch.15 rule 5)
bool IsDSTCrossoverWeek()
{
   datetime utc = UtcNow();
   MqlDateTime t; TimeToStruct(utc, t);
   datetime octT = DSTTransitionUTC(t.year, 10);
   datetime aprT = DSTTransitionUTC(t.year, 4);
   if(utc >= octT && utc < octT + 7 * 86400) return true;
   if(utc >= aprT && utc < aprT + 7 * 86400) return true;
   return false;
}

bool IsPastHardFlat()
{
   // No session filter means no hard flat - positions run until their own
   // stop, target, time stop or stall exit fires.
   if(!InpUseSessionFilter) return false;

   MqlDateTime s; TimeToStruct(SydneyNow(), s);
   if(s.day_of_week == 0 || s.day_of_week == 6) return true;
   int mins = s.hour * 60 + s.min;
   // Between the hard flat and the next Asia block, nothing of ours may be open
   return (mins >= S1_HARD_FLAT_MIN) || (mins < S1_ASIA_START_MIN);
}

void MeasureServerOffset()
{
   long delta = (long)(TimeCurrent() - TimeGMT());
   g_serverUTCOffsetSec = (int)(MathRound(delta / 900.0) * 900);   // brokers sit on clean offsets
}

// Live only: TimeGMT() is derived from the host clock and is not modelled
// in the tester, so a drift check there would fire on nothing.
void CheckClockDrift()
{
   if(MQLInfoInteger(MQL_TESTER)) return;

   long delta   = (long)(TimeCurrent() - TimeGMT());
   long rounded = (long)(MathRound(delta / 900.0) * 900);

   if(rounded != g_serverUTCOffsetSec)
   {
      PrintFormat("S1 clock: broker offset changed %d -> %d seconds (broker DST boundary)",
                  g_serverUTCOffsetSec, (int)rounded);
      Notify(StringFormat("Broker server offset changed to %d h. Session boundaries re-anchored.",
                          (int)(rounded / 3600)));
      g_serverUTCOffsetSec = (int)rounded;
   }
   else if(MathAbs(delta - rounded) > 30)
   {
      Print("S1 HALT: host clock drift exceeds 30 s versus broker server time");
      g_tradingPermitted = false;
      Notify("CRITICAL: host clock drift over 30 s. Trading halted.");
   }
}

//====================================================================
//  RISK
//====================================================================
double EffectiveRiskPct()
{
   double p = MathMin(InpRiskPercent, S1_MAX_RISK_PCT);
   if(p > 1.0) p = 1.0;                       // Ch.5: 1% maximum, ever
   if(S1_HALVE_IN_CROSSOVER && IsDSTCrossoverWeek()) p *= 0.5;
   if(p < 0.01) p = 0.01;
   return p;
}

// Always rounds DOWN. Below the broker minimum returns 0 = no trade (spec s12.1).
double LotsFromStop(const double riskMoney, const double stopDistance)
{
   if(stopDistance <= 0.0) return 0.0;

   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickValue <= 0.0 || tickSize <= 0.0) return 0.0;

   double moneyPerPriceUnit = tickValue / tickSize;
   double raw  = riskMoney / (stopDistance * moneyPerPriceUnit);

   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(step <= 0.0) return 0.0;

   double lots = MathFloor(raw / step) * step;

   if(lots < vmin)
   {
      PrintFormat("S1 sizing: computed %.4f lots, below minimum %.4f - NO TRADE", raw, vmin);
      return 0.0;                              // never round up to the minimum
   }
   if(lots > vmax) return 0.0;

   return NormalizeDouble(lots, 2);
}

double MoneyAtRisk(const double lots, const double stopDistance)
{
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickValue <= 0.0 || tickSize <= 0.0) return 0.0;
   return lots * stopDistance * (tickValue / tickSize);
}

void SplitLots(const double total, double &lotsTP1, double &lotsRunner)
{
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   if(step <= 0.0) step = 0.01;

   lotsTP1 = MathFloor((total * S1_TP1_FRACTION) / step) * step;
   lotsTP1 = NormalizeDouble(lotsTP1, 2);
   lotsRunner = NormalizeDouble(total - lotsTP1, 2);

   // If either leg is untradeable, the whole size goes to TP1 and there is no runner.
   if(!g_hedging || lotsTP1 < vmin || lotsRunner < vmin)
   {
      lotsTP1 = NormalizeDouble(total, 2);
      lotsRunner = 0.0;
   }
}

// Live open risk across everything we own, in R. A stop at or beyond
// entry contributes 0R (spec s12.3).
double OpenRiskInR()
{
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   double oneR   = equity * EffectiveRiskPct() / 100.0;
   if(oneR <= 0.0) return 0.0;

   double total = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0) continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;

      string sym  = PositionGetString(POSITION_SYMBOL);
      double open = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl   = PositionGetDouble(POSITION_SL);
      double lots = PositionGetDouble(POSITION_VOLUME);
      long   type = PositionGetInteger(POSITION_TYPE);
      if(sl <= 0.0) { total += oneR; continue; }      // unknown risk: assume a full R

      double adverse = (type == POSITION_TYPE_BUY) ? (open - sl) : (sl - open);
      if(adverse <= 0.0) continue;                    // at or past breakeven

      double tv = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
      double ts = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
      if(tv <= 0.0 || ts <= 0.0) continue;
      total += lots * adverse * (tv / ts);
   }
   return total / oneR;
}

//--- shared day state -------------------------------------------------
double DayR()      { return GVGet(GKey("dayR"), 0.0); }
int    DayLosses() { return (int)GVGet(GKey("dayLosses"), 0); }
bool   IsHalted()  { return GVGet(GKey("halted"), 0.0) > 0.5; }

void SetHalted(const string why)
{
   if(IsHalted()) return;
   GVSet(GKey("halted"), 1.0);
   Print("S1 DAILY STOP: ", why, " - halted for the rest of the Sydney trading day");
   Notify(StringFormat("DAILY STOP HIT (%s). Day %.2fR, %d losses. No further entries today.",
                       why, DayR(), DayLosses()));
}

void RollTradingDay()
{
   MqlDateTime s; TimeToStruct(SydneyNow(), s);
   int stamp = s.year * 1000 + s.day_of_year;

   if((int)GVGet(GKey("dayStamp"), -1) != stamp)
   {
      GVSet(GKey("dayStamp"),  stamp);
      GVSet(GKey("dayR"),      0.0);
      GVSet(GKey("dayLosses"), 0.0);
      GVSet(GKey("halted"),    0.0);
      GVSet(SKey("sessTrades"),   0.0);
      GVSet(SKey("consecLosses"), 0.0);
      OpenJournalForToday();
   }
}

//====================================================================
//  EXECUTION
//====================================================================
void ExecutePlan(SetupPlan &plan, GateResult &g[])
{
   double tp1Target = NormalizeDouble(plan.tp1, _Digits);
   double runnerTgt = NormalizeDouble(plan.runnerTP, _Digits);
   double stop      = NormalizeDouble(plan.stop, _Digits);

   bool ok1 = false, ok2 = false;
   ulong t1 = 0, t2 = 0;

   // Leg 1 - 75% with TP at VWAP. D4: stop and target attached at entry.
   if(plan.lotsTP1 > 0.0)
   {
      ok1 = (plan.dir > 0)
            ? trade.Buy (plan.lotsTP1, _Symbol, 0.0, stop, tp1Target, S1_COMMENT + " TP1")
            : trade.Sell(plan.lotsTP1, _Symbol, 0.0, stop, tp1Target, S1_COMMENT + " TP1");
      if(ok1) t1 = ResolvePositionTicket();
      else    PrintFormat("S1 ORDER FAILED (TP1 leg): retcode=%d %s",
                          trade.ResultRetcode(), trade.ResultRetcodeDescription());
   }

   // Leg 2 - 25% runner with TP at the opposite 1SD band. Hedging accounts only.
   if(ok1 && plan.lotsRunner > 0.0 && g_hedging)
   {
      ok2 = (plan.dir > 0)
            ? trade.Buy (plan.lotsRunner, _Symbol, 0.0, stop, runnerTgt, S1_COMMENT + " RUN")
            : trade.Sell(plan.lotsRunner, _Symbol, 0.0, stop, runnerTgt, S1_COMMENT + " RUN");
      if(ok2) t2 = ResolvePositionTicket();
      else    PrintFormat("S1 ORDER FAILED (runner leg): retcode=%d %s",
                          trade.ResultRetcode(), trade.ResultRetcodeDescription());
   }

   if(!ok1)
   {
      Notify("S1 ENTRY FAILED on " + _Symbol + ": " + trade.ResultRetcodeDescription());
      return;
   }

   g_tradeOpen   = true;
   g_posTP1      = t1;
   g_posRunner   = t2;
   g_entryPrice  = (trade.ResultPrice() > 0) ? trade.ResultPrice() : plan.entry;
   g_stopPrice   = stop;
   g_dir         = plan.dir;
   g_riskMoney   = plan.actualRisk;
   g_entryTime   = TimeCurrent();
   g_barsInTrade = 0;
   g_stallBars   = 0;
   g_tp1Done     = false;

   GVSet(SKey("sessTrades"), GVGet(SKey("sessTrades"), 0) + 1);

   JournalTrade("ENTRY", plan, 0.0, "");
   Notify(StringFormat("S1 ENTRY %s %s | %.2f lots (%.2f + %.2f) | entry %.*f stop %.*f TP1 %.*f runner %.*f | risk %.2f | 9/9 gates",
          _Symbol, DirName(plan.dir), plan.lots, plan.lotsTP1, plan.lotsRunner,
          _Digits, g_entryPrice, _Digits, stop, _Digits, tp1Target, _Digits, runnerTgt,
          plan.actualRisk));
}

void ShadowEntry(SetupPlan &plan)
{
   PrintFormat("S1 SHADOW %s %s: would enter %.2f lots @ %.*f, stop %.*f, TP1 %.*f, runner %.*f, risk %.2f (%.2f%%)",
               _Symbol, DirName(plan.dir), plan.lots, _Digits, plan.entry, _Digits, plan.stop,
               _Digits, plan.tp1, _Digits, plan.runnerTP, plan.actualRisk, plan.riskPctUsed);

   GVSet(SKey("sessTrades"), GVGet(SKey("sessTrades"), 0) + 1);
   JournalTrade("SHADOW_ENTRY", plan, 0.0, "");
   Notify(StringFormat("S1 SHADOW ENTRY %s %s | %.2f lots | entry %.*f stop %.*f TP1 %.*f | 9/9 gates",
          _Symbol, DirName(plan.dir), plan.lots, _Digits, plan.entry,
          _Digits, plan.stop, _Digits, plan.tp1));
}

//====================================================================
//  TRADE MANAGEMENT (Ch.7 rules 8-10)
//====================================================================
void ManageTrade(const bool newBar)
{
   if(newBar)
   {
      g_barsInTrade++;
      ComputeVWAPBands();
   }

   bool tp1Alive    = PositionAlive(g_posTP1);
   bool runnerAlive = PositionAlive(g_posRunner);

   if(!tp1Alive && !runnerAlive) return;      // DetectTradeClosed handles the bookkeeping

   // Rule 9: TP1 has filled -> move the runner's stop to breakeven
   if(!tp1Alive && runnerAlive && !g_tp1Done)
   {
      g_tp1Done = true;
      if(S1_BREAKEVEN_AFTER)
      {
         double be = NormalizeDouble(g_entryPrice, _Digits);
         if(PositionSelectByTicket(g_posRunner))
            trade.PositionModify(g_posRunner, be, PositionGetDouble(POSITION_TP));
      }
      Print("S1: TP1 filled at VWAP, runner stop moved to breakeven");
      Notify("S1 " + _Symbol + ": TP1 filled at VWAP, runner at breakeven.");
   }

   double px = (g_dir > 0) ? SymbolInfoDouble(_Symbol, SYMBOL_BID)
                           : SymbolInfoDouble(_Symbol, SYMBOL_ASK);

   // Rule 10: time stop - VWAP not reached within 10 bars
   if(!g_tp1Done && newBar && g_barsInTrade >= S1_TIME_STOP_BARS)
   {
      Print("S1: time stop - VWAP not reached in ", g_barsInTrade, " bars, rotation thesis stale");
      CloseAllOurs("time stop");
      return;
   }

   // Rule 9: runner stalling at VWAP for 6+ candles
   if(g_tp1Done && runnerAlive && newBar && g_vwapValid && g_sd > 0.0)
   {
      double distSD = MathAbs(px - g_vwap) / g_sd;
      if(distSD < 0.25) g_stallBars++;
      else              g_stallBars = 0;

      if(g_stallBars >= S1_RUNNER_STALL_BARS)
      {
         Print("S1: runner stalled at VWAP for ", g_stallBars, " candles - closing");
         CloseAllOurs("runner stalled at VWAP");
         return;
      }
   }
}

// The order ticket is not the position ticket. Resolve it through the
// resulting deal's DEAL_POSITION_ID, which is the position ticket on a
// hedging account. Falls back to the order ticket if history is not ready.
ulong ResolvePositionTicket()
{
   ulong deal = trade.ResultDeal();
   if(deal > 0 && HistoryDealSelect(deal))
   {
      long posId = HistoryDealGetInteger(deal, DEAL_POSITION_ID);
      if(posId > 0) return (ulong)posId;
   }
   return trade.ResultOrder();
}

bool PositionAlive(const ulong ticket)
{
   if(ticket == 0) return false;
   return PositionSelectByTicket(ticket);
}

bool HasOurPositions()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == InpMagic) return true;
   }
   return false;
}

void CloseAllOurs(const string why)
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol)  continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic) continue;
      trade.PositionClose(tk);
   }
   Print("S1: closed all positions on ", _Symbol, " - ", why);
}

void HardFlat(const string why)
{
   if(!HasOurPositions()) return;
   CloseAllOurs(why);
   Notify("S1 HARD FLAT on " + _Symbol + ": " + why);
}

// Convert a finished trade into R and update the shared day state
void DetectTradeClosed()
{
   if(!g_tradeOpen) return;
   if(HasOurPositions()) return;

   double profit = RealisedProfitSince(g_entryTime);
   double R = (g_riskMoney > 0.0) ? profit / g_riskMoney : 0.0;

   GVSet(GKey("dayR"), DayR() + R);

   if(R < 0.0)
   {
      GVSet(GKey("dayLosses"),    DayLosses() + 1);
      GVSet(SKey("consecLosses"), GVGet(SKey("consecLosses"), 0) + 1);
   }
   else
   {
      GVSet(SKey("consecLosses"), 0.0);
   }

   int minutes = (int)((TimeCurrent() - g_entryTime) / 60);

   PrintFormat("S1 %s CLOSED: %.2fR (%.2f) in %d min | day %.2fR, %d losses | consec %d",
               _Symbol, R, profit, minutes, DayR(), DayLosses(),
               (int)GVGet(SKey("consecLosses"), 0));

   SetupPlan p; ZeroPlan(p);
   p.dir = g_dir; p.entry = g_entryPrice; p.stop = g_stopPrice; p.riskMoney = g_riskMoney;
   JournalTrade("EXIT", p, R, StringFormat("minutes=%d", minutes));

   Notify(StringFormat("S1 EXIT %s: %.2fR in %d min. Day %.2fR, %d losses.",
                       _Symbol, R, minutes, DayR(), DayLosses()));

   if(DayR() <= -S1_DAILY_STOP_R)          SetHalted("dayR");
   if(DayLosses() >= S1_DAILY_STOP_LOSSES) SetHalted("losses");

   g_tradeOpen  = false;
   g_posTP1     = 0;
   g_posRunner  = 0;
   g_tp1Done    = false;
   g_barsInTrade= 0;
   g_stallBars  = 0;
   g_riskMoney  = 0.0;
}

double RealisedProfitSince(const datetime from)
{
   if(!HistorySelect(from - 5, TimeCurrent() + 60)) return 0.0;

   double total = 0.0;
   int deals = HistoryDealsTotal();
   for(int i = 0; i < deals; i++)
   {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0) continue;
      if(HistoryDealGetString(d, DEAL_SYMBOL) != _Symbol)  continue;
      if(HistoryDealGetInteger(d, DEAL_MAGIC) != InpMagic) continue;
      if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN) continue;
      total += HistoryDealGetDouble(d, DEAL_PROFIT)
             + HistoryDealGetDouble(d, DEAL_SWAP)
             + HistoryDealGetDouble(d, DEAL_COMMISSION);
   }
   return total;
}

//====================================================================
//  JOURNAL (D7, Ch.16)
//====================================================================
void OpenJournalForToday()
{
   if(!InpJournalEnabled) return;
   MqlDateTime s; TimeToStruct(SydneyNow(), s);
   g_journalFile = StringFormat("%s\\S1_%04d-%02d-%02d.csv",
                                S1_JOURNAL_DIR, s.year, s.mon, s.day);

   if(!FileIsExist(g_journalFile))
   {
      int h = FileOpen(g_journalFile, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ, ',');
      if(h != INVALID_HANDLE)
      {
         FileWrite(h, "seq", "type", "ts_server", "ts_sydney", "symbol", "direction",
                      "entry_allowed", "first_blocker_id", "first_blocker_name", "first_blocker_reason",
                      "g1", "g2", "g3", "g4", "g5", "g6", "g7", "g8", "g9",
                      "adx5", "adx15", "chop15", "atr", "rvol", "volume_kind",
                      "vwap", "upper2sd", "lower2sd",
                      "entry", "stop", "tp1", "runner_tp", "lots",
                      "intended_risk_pct", "actual_risk", "distance_to_vwap_r",
                      "rejection_type", "result_r", "extra",
                      "dst_crossover_week", "execute_mode");
         FileClose(h);
      }
   }
}

void JournalEvaluation(const int dir, GateResult &g[], const bool allowed,
                       const int blocker, SetupPlan &plan)
{
   if(!InpJournalEnabled) return;

   int h = FileOpen(g_journalFile, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ, ',');
   if(h == INVALID_HANDLE) return;
   FileSeek(h, 0, SEEK_END);

   g_evalSeq++;

   string blockerName = "", blockerReason = "";
   for(int i = 0; i < 9; i++)
      if(g[i].id == blocker) { blockerName = g[i].name; blockerReason = g[i].reason; }

   FileWrite(h,
      IntegerToString(g_evalSeq), "evaluation",
      TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS),
      TimeToString(SydneyNow(),  TIME_DATE | TIME_SECONDS),
      _Symbol, DirName(dir),
      (allowed ? "true" : "false"),
      IntegerToString(blocker), blockerName, Csv(blockerReason),
      GateCell(g[0]), GateCell(g[1]), GateCell(g[2]), GateCell(g[3]), GateCell(g[4]),
      GateCell(g[5]), GateCell(g[6]), GateCell(g[7]), GateCell(g[8]),
      DoubleToString(plan.adx5, 2), DoubleToString(plan.adx15, 2),
      DoubleToString(plan.chop15, 2), DoubleToString(plan.atr, _Digits),
      DoubleToString(plan.rvol, 3), g_volumeKind,
      DoubleToString(g_vwap, _Digits), DoubleToString(g_upper2, _Digits),
      DoubleToString(g_lower2, _Digits),
      DoubleToString(plan.entry, _Digits), DoubleToString(plan.stop, _Digits),
      DoubleToString(plan.tp1, _Digits), DoubleToString(plan.runnerTP, _Digits),
      DoubleToString(plan.lots, 2),
      DoubleToString(plan.riskPctUsed, 3), DoubleToString(plan.actualRisk, 2),
      DoubleToString(plan.distanceToVWAPinR, 2),
      plan.rejectionType, "", "",
      (IsDSTCrossoverWeek() ? "true" : "false"),
      (InpExecute ? "LIVE" : "SHADOW"));

   FileClose(h);
}

void JournalTrade(const string type, SetupPlan &plan, const double resultR, const string extra)
{
   if(!InpJournalEnabled) return;

   int h = FileOpen(g_journalFile, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ, ',');
   if(h == INVALID_HANDLE) return;
   FileSeek(h, 0, SEEK_END);

   g_evalSeq++;
   FileWrite(h,
      IntegerToString(g_evalSeq), type,
      TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS),
      TimeToString(SydneyNow(),  TIME_DATE | TIME_SECONDS),
      _Symbol, DirName(plan.dir),
      "true", "0", "", "",
      "", "", "", "", "", "", "", "", "",
      DoubleToString(plan.adx5, 2), DoubleToString(plan.adx15, 2),
      DoubleToString(plan.chop15, 2), DoubleToString(plan.atr, _Digits),
      DoubleToString(plan.rvol, 3), g_volumeKind,
      DoubleToString(g_vwap, _Digits), DoubleToString(g_upper2, _Digits),
      DoubleToString(g_lower2, _Digits),
      DoubleToString(plan.entry, _Digits), DoubleToString(plan.stop, _Digits),
      DoubleToString(plan.tp1, _Digits), DoubleToString(plan.runnerTP, _Digits),
      DoubleToString(plan.lots, 2),
      DoubleToString(plan.riskPctUsed, 3), DoubleToString(plan.actualRisk, 2),
      DoubleToString(plan.distanceToVWAPinR, 2),
      plan.rejectionType, DoubleToString(resultR, 3), Csv(extra),
      (IsDSTCrossoverWeek() ? "true" : "false"),
      (InpExecute ? "LIVE" : "SHADOW"));

   FileClose(h);
}

string GateCell(const GateResult &g)
{
   return StringFormat("%s|%s|%s", StatusName(g.status), Csv(g.reason), Csv(g.observed));
}

// Commas inside a reason string would split the CSV row into extra columns.
string Csv(const string s)
{
   string out = s;
   StringReplace(out, ",", ";");
   StringReplace(out, "\n", " ");
   StringReplace(out, "\"", "'");
   return out;
}

//====================================================================
//  NOTIFY (optional; needs the Telegram host whitelisted in MT5)
//====================================================================
void Notify(const string message)
{
   if(StringLen(InpTelegramToken) == 0 || StringLen(InpTelegramChatID) == 0) return;

   string url = "https://api.telegram.org/bot" + InpTelegramToken + "/sendMessage";
   string payload = "chat_id=" + InpTelegramChatID + "&text=" + UrlEncode(message);

   char post[], result[];
   string headers = "Content-Type: application/x-www-form-urlencoded\r\n";
   string resultHeaders;
   StringToCharArray(payload, post, 0, StringLen(payload), CP_UTF8);
   ArrayResize(post, StringLen(payload));

   int code = WebRequest("POST", url, headers, 5000, post, result, resultHeaders);
   if(code == -1)
      Print("S1 notify: WebRequest failed (", GetLastError(),
            "). Whitelist https://api.telegram.org in Tools > Options > Expert Advisors.");
}

string UrlEncode(const string text)
{
   string out = "";
   int len = StringLen(text);
   for(int i = 0; i < len; i++)
   {
      ushort ch = StringGetCharacter(text, i);
      if((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
         (ch >= '0' && ch <= '9') || ch == '-' || ch == '_' || ch == '.' || ch == '~')
         out += ShortToString(ch);
      else if(ch == ' ') out += "%20";
      else               out += StringFormat("%%%02X", ch);
   }
   return out;
}

//====================================================================
//  SMALL HELPERS
//====================================================================
void ZeroPlan(SetupPlan &p)
{
   p.valid = false; p.dir = 0; p.entry = 0; p.stop = 0; p.tp1 = 0; p.runnerTP = 0;
   p.stopDistance = 0; p.lots = 0; p.lotsTP1 = 0; p.lotsRunner = 0;
   p.riskMoney = 0; p.actualRisk = 0; p.riskPctUsed = 0; p.rejectionType = "";
   p.adx5 = 0; p.adx15 = 0; p.chop15 = 0; p.atr = 0; p.rvol = 0; p.distanceToVWAPinR = 0;
}

GateResult MakeNA(const int id, const string name)
{
   GateResult r;
   r.id = id; r.name = name; r.status = GATE_NA;
   r.reason = "not evaluated (earlier veto)"; r.observed = "";
   return r;
}

string GateName(const int id)
{
   switch(id)
   {
      case 1: return "news_clear";
      case 2: return "session_window";
      case 3: return "regime";
      case 4: return "band_walk_veto";
      case 5: return "stretch";
      case 6: return "rejection_trigger";
      case 7: return "volume_veto";
      case 8: return "stop_valid";
      case 9: return "risk_budget";
   }
   return "unknown";
}

string GateReasonById(GateResult &g[], const int id)
{
   for(int i = 0; i < 9; i++) if(g[i].id == id) return g[i].reason;
   return "";
}

string StatusName(const ENUM_GATE_STATUS s)
{
   switch(s)
   {
      case GATE_PASS: return "PASS";
      case GATE_FAIL: return "FAIL";
      case GATE_VETO: return "VETO";
      case GATE_NA:   return "NA";
   }
   return "?";
}

string DirName(const int dir) { return (dir > 0) ? "LONG" : "SHORT"; }
//+------------------------------------------------------------------+
