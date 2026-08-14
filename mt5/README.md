# MT5 Expert Advisors

| EA | Strategy | Chart | Status |
|---|---|---|---|
| [`S1_VWAP_BandFade_EA.mq5`](#s1_vwap_bandfade_eamq5) | S1 — VWAP Band Mean Reversion (*The Trading Mentorship* Ch.7) | M5 | Ships in **shadow mode** |
| [`US30_TrendPullback_EA.mq5`](#us30_trendpullback_eamq5) | D1→H4→H1 trend pullback on US30 | H1 | Draft, not backtested |

Neither EA has been compiled or backtested in this repository — there is no MQL5 compiler here. Compile in MetaEditor (F7) before use.

---

## S1_VWAP_BandFade_EA.mq5

Faithful implementation of **Strategy S1 — VWAP Band Mean Reversion**, following *The Trading Mentorship* Ch.7 (with Ch.3 regime, Ch.5 risk, Ch.15 blocks, Ch.16 journal) and the *S1 Autotrader Build Specification v1.0*.

The nine-item **S1 Confirmation Checklist** is implemented as nine hard gates. Directive **D1**: all nine must pass. Eight of nine is a no-trade, identically to zero of nine — there is no scoring anywhere in the entry path.

Full requirement-by-requirement mapping, including every deviation and known gap: **[`docs/mt5-ea/S1_EA_SPEC_COMPLIANCE.md`](../docs/mt5-ea/S1_EA_SPEC_COMPLIANCE.md)** — read this before running it.

### The nine gates

| # | Gate | Blocks when |
|---|---|---|
| 1 | News clear | Red-folder event for the symbol's currency within ±15 min. Calendar unusable ⇒ **FAIL** (never "assume clear") |
| 2 | Session window | Outside Asia 11:30–16:30 Sydney, or inside London's first 30 min / NY's first 30 min / the 07:00–09:00 rollover dead zone |
| 3 | Regime | M15 card not RANGE (ADX<20 **and** CHOP>61.8), **or** M5 ADX ≥ 25, **or** M5 ADX rising > +3 in 3 bars |
| 4 | Band-walk veto **(most often skipped)** | 3+ of the last 6 closes outside the 2SD band on the faded side |
| 5 | Stretch | Bar low/high has not touched or pierced the 2SD band. No tolerance parameter — "almost" is not a setup |
| 6 | Rejection trigger | No closed pin or engulfing bar closing back inside the band. Doji is not accepted |
| 7 | Volume veto **(most often skipped)** | Trigger RVOL > 1.2 — a surge into the band is initiative, not exhaustion |
| 8 | Stop valid | Stop < 0.8×ATR, inside the broker stops level, or spread > `MaxSpreadATRMult`×ATR |
| 9 | Risk budget | Daily stop hit (−2R or 2 losses, **all symbols**), open risk would exceed 3R, 3 session trades taken, 2 consecutive losses on this symbol, or a position already open |

### Install and run

1. Copy `Experts/S1_VWAP_BandFade_EA.mq5` into `MQL5/Experts/` in your terminal's data folder and compile (F7).
2. Attach **one instance per symbol**, each on that symbol's **M5 chart**. Cross-symbol state (the −2R daily stop, the 3R portfolio ceiling) is shared automatically through terminal global variables.
3. Leave `InpExecute = false`. It ships in shadow mode by design (directive D5) and stays there until the four conditions in §6 of the compliance doc are met.

### Per-symbol settings

| Symbol | `InpVWAPAnchor` | `InpAnchorSydneyHour` | `InpMaxSpreadATRMult` |
|---|---|---|---|
| US100 / US30 / US500 | `ANCHOR_BROKER_DAY` | — | 0.15 |
| XAUUSD | `ANCHOR_SYDNEY_FIXED` | 10 | 0.15 |
| BTCUSD / ETHUSD | `ANCHOR_SYDNEY_FIXED` | 10 | 0.25 |

The crypto and gold 10:00 anchor is an **operator decision, not a book rule** — journal it so it can be tested against alternatives later.

### All 14 inputs

Everything the book *fixes* is a constant in the source under a `BOOK CONSTANTS` banner, not an input. Ch.7's thresholds — the 2SD band, ADX 20/25, CHOP 61.8, RVOL 1.2, 0.8×ATR, 75/25, −2R, 3 trades — are **rules, not tuning knobs**, and exposing them as inputs is precisely how the setup drift in spec §19 gets in. Change one and you are changing the strategy; do it in the source, in a commit, with a date on it.

| Group | Input | Default | Notes |
|---|---|---|---|
| Mode | `InpExecute` | **false** | Shadow mode. Identical code path; the broker call becomes a journal write |
| | `InpMagic` | 810001 | |
| | `InpRiskPercent` | 0.5 | Hard-clamped at 1.0. Halved automatically in DST crossover weeks |
| Filters | `InpUseNewsFilter` | true | Gate 1. **Off is a rule change** — see below |
| | `InpUseSessionFilter` | true | Gate 2 + the 16:45 hard flat. **Off is a rule change** — see below |
| | `InpBrokerGMTOffset` | 2 | Your broker's GMT offset. Everything Sydney is derived from this |
| Per-symbol | `InpVWAPAnchor` | `ANCHOR_BROKER_DAY` | Indices broker-day; gold and crypto `ANCHOR_SYDNEY_FIXED` |
| | `InpAnchorSydneyHour` | 10 | Only used when the anchor is Sydney-fixed |
| | `InpMaxSpreadATRMult` | 0.15 | 0.15 index/gold, 0.25 crypto |
| Variant | `InpStopRule` | `STOP_BOOK_FURTHER` | Book Ch.7 r7, or the spec's literal `max()` — compliance §4.2 |
| Diagnostics | `InpJournalEnabled` | true | CSV row per bar per direction (D7) |
| | `InpVerboseLog` | true | Prints the blocking gate whenever it changes |
| | `InpTelegramToken` / `InpTelegramChatID` | empty | Empty = notifications off. Needs `api.telegram.org` whitelisted |

### The two filters you can switch off

`InpUseNewsFilter` and `InpUseSessionFilter` exist because you may want to test the core edge without them. Both are honest about it: the gate reports **NA** rather than PASS, the journal records `news_filter=OFF` / `session_filter=OFF` on every row, and the EA prints a `RULE CHANGE` warning at init. Nothing is hidden.

What you give up:

- **News filter off** — entries can land inside a CPI or FOMC print. Ch.7 lists "fading a news impulse" as a named failure mode: a candle through the band on a release is not exhaustion, it is repricing.
- **Session filter off** — the EA trades 24/5 and **the 16:45 hard flat is disabled**, so positions run until their own stop, target, time stop or stall exit. Ch.7's closing box is blunt that outside the Asian rotation S1 "is not a strategy at all", and the London and NY opens are where band-fading gets run over. The frequency cap becomes 3 trades per *day* instead of per block.

Gates 3–9 — regime, band walk, stretch, rejection, volume, stop, risk — cannot be switched off at all. They are the strategy.

### Journal

`MQL5/Files/S1_Journal/S1_YYYY-MM-DD.csv`, one file per Sydney trading day. Every row carries all nine gate verdicts with their `observed` values, the first blocking gate, and the Ch.7 journaling fields (ADX at entry, band touched, rejection type, volume behaviour and kind, distance-to-VWAP in R, result in R, time in trade, intended vs actual risk). In shadow mode this file is the only product — which is the point.

### Backtesting

**Set `InpBrokerGMTOffset` to your broker's actual offset first.** Every Sydney time is derived from it, and `TimeGMT()` is deliberately not used for the session clock because the Strategy Tester does not model it — it returns server time, which silently shifts the whole trading window. Check the init line: it now prints `server HH:MM -> Sydney HH:MM (GMT+n)` so you can confirm the mapping in one glance.

If your terminal's economic calendar is empty in the tester, gate 1 fails on every bar and the run takes zero trades. That is directive D3 behaving correctly. Either sync the calendar in the live terminal first, or set `InpUseNewsFilter = false` for the backtest and accept that gate 1 was not tested.

The EA logs the blocking gate every time it *changes*, so a run that takes no trades still tells you which gate is responsible. Silence after the init line means nothing is being evaluated at all.

---

## US30_TrendPullback_EA.mq5

Multi-timeframe trend-pullback EA for US30 (Dow Jones CFD). D1 sets the bias, H4 arms a pullback setup, H1 triggers the entry. Targets 2–3 trades/week, one position at a time, with hard daily-loss and max-drawdown halts. Full rules: [`docs/mt5-ea/US30_EA_SPEC.md`](../docs/mt5-ea/US30_EA_SPEC.md).

### Install & compile

1. Open MetaEditor (F4 from MT5) → copy `Experts/US30_TrendPullback_EA.mq5` into `MQL5/Experts/` of your terminal's data folder.
2. Compile (F7). **The repo has no MQL5 compiler — compilation must be verified in MetaEditor.**
3. Attach to an **H1 chart** of your broker's US30 symbol (`US30`, `US30.cash`, `DJ30`, `WS30`…). Enable Algo Trading.

### Before going anywhere near real money

1. Check your broker's **server timezone** and adjust the session inputs. Defaults assume a GMT+2/+3 server (common for MT5 brokers), where the NYSE open 09:30 ET ≈ 16:30 server: Session A `16:35–18:30`, Session B `22:00–22:45`. If your server differs, shift all session/weekend/news hours accordingly.
2. Run the Strategy Tester ("Every tick based on real ticks", ≥5 years) per the validation protocol in [`docs/mt5-ea/VALIDATION.md`](../docs/mt5-ea/VALIDATION.md).
3. Forward-test on demo 4–8 weeks.

### Inputs

| Input | Default | Range / notes |
|---|---|---|
| `AllowShorts` | false | Shorts use a stricter D1 filter (ADX ≥ 25) |
| `SetupExpiryH4Bars` | 12 | Armed setup lifetime (≈2 trading days) |
| `SwingLookbackH1` | 6 | H1 bars scanned for the swing-point stop |
| `RiskPercent` | 1.0 | Clamped 0.25–2.0 in code |
| `SL_ATR_Mult` | 1.5 | Initial SL ATR(14,H4) multiple |
| `TP_RMultiple` | 2.0 | Take profit in R |
| `BE_TriggerR` | 1.0 | Break-even trigger |
| `Trail_TriggerR` / `Trail_ATR_Mult` | 1.5 / 1.0 | ATR(14,H1) trail after +1.5R |
| `DailyLossHaltPct` | 2.0 | Flatten + stand down for the day |
| `MaxDDHaltPct` | 8.0 | Flatten + disable EA (delete global variable `US30TP_<sym>_DIS` to re-enable) |
| `MaxTradesPerWeek` | 3 | Weekly entry cap |
| `SessA_*` / `SessB_*` | 16:35–18:30 / 22:00–22:45 | **Server time** — cash-open window & power hour |
| `MaxSpreadPoints` | 600 | Max spread at entry (tune per broker) |
| `CloseBeforeWeekend` | true | No late-Friday entries; flatten Friday 22:30 server |
| `UseNewsBlackout` + `News*` | false | Manual daily blackout window until calendar integration (M4) |
| `MagicNumber` | 30193001 | Change if running multiple instances |

### Behavior notes

- Signals evaluate **once per closed H1 bar**; only risk guards (halts, break-even, trailing, weekend flatten) run every tick.
- Survives restarts: equity high-water mark, weekly trade count, and the disabled flag persist in terminal global variables; an open position's entry/risk is re-read from the position itself.
- Hard-banned by design: martingale, grid, averaging down, stop widening, trading without a stop loss.
