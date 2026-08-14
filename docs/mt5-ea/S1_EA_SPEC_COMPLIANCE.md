# S1 VWAP Band Fade EA — Specification Compliance

Maps `mt5/Experts/S1_VWAP_BandFade_EA.mq5` against **The Trading Mentorship** Ch.7 (with Ch.3, 5, 15, 16) and the **S1 Autotrader Build Specification v1.0**.

Precedence used throughout, per spec §0: **book rules > build spec > implementation convenience.** Where the two disagreed, the conflict was surfaced and decided by the operator rather than resolved silently in code — those decisions are recorded in §4 below.

---

## 1 · The nine gates (Ch.7 p.28 checklist / spec §11)

All nine are hard gates. `EvaluateDirection()` runs them in order for **both** directions on every closed M5 bar. A `VETO` short-circuits the remainder (they journal as `NA`); a `FAIL` does not, so the journal still shows how close the rest were.

| # | Gate | Type | Implementation | Rule enforced |
|---|---|---|---|---|
| 1 | `news_clear` | VETO | `Gate1_NewsClear()` / `NewsVerdict()` | No `CALENDAR_IMPORTANCE_HIGH` event for the symbol's currencies within ±15 min. Holidays are informational, not blocking. |
| 2 | `session_window` | VETO | `Gate2_SessionWindow()` | Inside the Asia block 11:30–16:30 Sydney; banned: first 30 min of London (17:00–17:30), first 30 min of NY (23:30–00:00), rollover dead zone 07:00–09:00, weekends. |
| 3 | `regime` | VETO | `Gate3_Regime()` | **Three separate conditions, not merged:** M15 card RANGE (ADX < 20 **and** CHOP > 61.8), **and** M5 ADX < 25, **and** not rising steeply (`ADX[t] > ADX[t−3] + 3`). Requires ≥100 closed bars; NaN ⇒ FAIL. |
| 4 | `band_walk_veto` | VETO | `Gate4_BandWalkVeto()` | **MOST OFTEN SKIPPED.** Fewer than 3 of the last 6 closes outside the 2SD band *on the faded side*. Each close is compared against the band **as it stood on that bar** (`g_histLower2[]`/`g_histUpper2[]`), not against today's final band. |
| 5 | `stretch` | REQUIRED | `Gate5_Stretch()` | Long: `low <= lower_2sd`. Short: `high >= upper_2sd`. Touch or pierce qualifies. **No tolerance parameter exists and none may be added.** |
| 6 | `rejection_trigger` | REQUIRED | `Gate6_RejectionTrigger()` | Closed bar, pin **or** engulfing, closing back inside the band. Pin: `wick ≥ 2.0 × body` and close within 0.66 of the range. Engulf: `body ≥ prev.body`, `close ≥ prev.open`, `open ≤ prev.close`. **Doji is not accepted.** |
| 7 | `volume_veto` | VETO | `Gate7_VolumeVeto()` | **MOST OFTEN SKIPPED.** `rvol = trigger.volume / vol_ma_20`; VETO if `> 1.2`. Zero or NaN MA ⇒ FAIL, never PASS. `volume_kind` recorded on every row. |
| 8 | `stop_valid` | REQUIRED | `Gate8_StopValid()` | Stop from the rejection wick (± one spread + one tick, read live) versus the band ± 0.3 × ATR — see §4.2 for which is chosen. Distance must be ≥ 0.8 × ATR and beyond the broker stops level. Spread > `MaxSpreadATRMult × ATR` ⇒ FAIL. |
| 9 | `risk_budget` | VETO | `Gate9_RiskBudget()` | Daily stop not hit (−2R **or** 2 losses, all symbols); open risk + this entry ≤ 3R; session trades < 3; consecutive losses on this symbol < 2; no existing position on this symbol. Sizing happens here so the 3R check includes the pending entry. |

## 2 · Prime directives (spec §1)

| | Directive | How it is enforced |
|---|---|---|
| **D1** | All gates must pass; no scoring | `EvaluateDirection()` sets `allowed = false` on the first FAIL or VETO. There is no weighting, threshold, or majority anywhere in the entry path. |
| **D2** | Closed candles only | `IsNewBar()` gates all evaluation; every read uses shift ≥ 1. The forming bar is never touched. |
| **D3** | Unknown equals FAIL | Missing ADX/ATR/volume/bands, NaN values, warm-up shortfall, and an unusable calendar all return FAIL with a reason. Nothing assumes safe. |
| **D4** | Risk is broker-side, always | SL and TP are passed in the same `trade.Buy/Sell` call as the entry. There is no software-watched stop. Startup reconciliation attaches a stop to any orphan position or closes it. |
| **D5** | Shadow mode is the default | `InpExecute = false`. The code path to `ShadowEntry()` is identical up to the broker call, which becomes a journal write. |
| **D6** | Daily stop is a global kill switch | State lives in terminal global variables under the shared `S1G_` prefix, so **every chart instance sees one combined tally**. `halted` persists across restarts — a crash-restart loop cannot reset it. |
| **D7** | Every evaluation is journalled | One CSV row per bar, per symbol, per direction, including no-trades, with the first blocking gate and all nine gates' observed values. |

## 3 · Execution, risk and management

| Item | Source | Implementation |
|---|---|---|
| Entry | Ch.7 r6 | Market at the close of the rejection bar. |
| TP1 / runner | Ch.7 r8–9, spec §13.2 | **Split positions at entry:** 75% with TP = VWAP, 25% with TP = opposite 1SD, both carrying the same stop. Both fully broker-side — no software management needed for either target. |
| Netting fallback | spec §13.3 | `ACCOUNT_MARGIN_MODE` checked at startup. On a netting account: single position, TP at VWAP, no runner, degradation logged and notified. |
| Breakeven | Ch.7 r9 | Runner's stop → entry once the TP1 leg is gone. |
| Runner stall | Ch.7 r9 | Closed after 6 bars within 0.25 SD of VWAP. |
| Time stop | Ch.7 r10 | Exit at market if VWAP is not reached within 10 bars (50 min). |
| Hard flat | Ch.15 | 16:45 Sydney, unconditional, magic-filtered, checked before any strategy logic in `OnTick` — strategy code cannot defer it. |
| Position sizing | Ch.5, spec §12.1 | `lots = risk_money / (distance × tick_value/tick_size)`, **always rounded down**. Below the broker minimum returns **0 = no trade** — never the minimum lot. `actual_risk` logged alongside intended. |
| Risk % | Ch.5 | 0.5% default, hard-clamped at 1.0%. |
| DST crossover | Ch.15 r5, spec §5.3 | `IsDSTCrossoverWeek()` halves risk for the 7 days after either Australian transition, and the flag is written to every journal row. |
| Portfolio risk | Ch.15 r2, spec §12.3 | `OpenRiskInR()` sums live positions from their **actual resting stops**; a position at or past breakeven contributes 0R. |
| Clock | spec §5 | UTC derived as `TimeCurrent() − InpBrokerGMTOffset`, then Sydney via AEST/AEDT computed from the Australian rules (first Sunday October / first Sunday April, both transitioning 16:00 UTC Saturday). `TimeGMT()` is deliberately **not** used for the session clock: it is not modelled in the Strategy Tester and silently returns server time there, shifting the whole window. |
| Clock drift | spec §19 | Broker/UTC offset measured at startup and re-checked hourly; an offset change is logged and notified, drift > 30 s halts trading. |
| VWAP bands | spec §7.1 | Session-anchored, **volume-weighted** SD. **Two-pass variance** is used deliberately: the spec warns the one-pass form suffers catastrophic cancellation on large-price instruments like NAS100, and at 5-minute resolution correctness beats speed. Negative variance clamped to zero. |
| CHOP | spec §7.4 | `100 × log10(ΣTR / (HH − LL)) / log10(n)` via ATR(1) on M15. Zero denominator returns 0 and the gate FAILs. |
| Journal | Ch.16, spec §15 | One CSV per Sydney trading day under `MQL5/Files/S1_Journal/`, carrying every Ch.7 journaling field: ADX at entry, band touched, rejection type, volume behaviour + kind, distance-to-VWAP in R, result R, time in trade, intended vs actual risk. |

## 4 · Deviations from the build spec — every one is deliberate and operator-approved

### 4.1 Architecture: MQL5 EA, not the Python system

The spec (§3–§17) describes a Python 3.11 service on a Windows host driving the MetaTrader5 package, and §14.4 explicitly rejects the compiled-EA architecture. **The operator chose the MQL5 EA.** Consequences, stated plainly:

- ✅ Runs in the Strategy Tester, runs on MQL5 VPS, needs no Windows Python host, no `tzdata`, no APScheduler, no symbol resolver.
- ✅ Every *trading rule* in the spec is implemented unchanged — the departure is the host, not the strategy.
- ❌ The spec's tests-first requirement (§17) has no MQL5 equivalent (see §5).
- ❌ Per-module structure (`clock.py`, `gates/engine.py`, YAML strategy definitions) collapses into one file. Gate thresholds are `input` parameters rather than version-controlled YAML, which weakens the §19 defence against setup drift — **the mitigation is that every parameter is written into every journal row**, so a quietly relaxed gate is visible in the data.

### 4.2 Gate 8 stop direction — a genuine book/spec contradiction

Spec §11 gate 8 writes `stop = max(trigger.low − buffer, lower_2sd − 0.3×ATR)` but labels it *"whichever is FURTHER"*. For a long, `max()` selects the **nearer** (tighter) stop — the opposite of the book's Ch.7 rule 7.

**Resolution: both, input-switchable.** `InpStopRule` defaults to `STOP_BOOK_FURTHER` (the book's wording — `min()` for longs, `max()` for shorts). `STOP_SPEC_MAX` reproduces the spec's pseudocode literally. The rule in force is written to every journal row so the two can be compared over 30 trades.

### 4.3 News source: MT5 economic calendar

The spec mandates the ForexFactory JSON feed with caching and a "Request Denied" guard. In MQL5 that needs `WebRequest` URL whitelisting and does not work in the Strategy Tester at all. **The operator chose the built-in MT5 calendar.**

The spec's core safety property is preserved exactly: *an empty result is never read as "no news."* `NewsVerdict()` first runs a **liveness probe** over a ±7-day window. If the calendar returns nothing over a whole week, the feed is judged unavailable and gate 1 returns **FAIL** (D3). Only when the calendar demonstrably has data does an empty ±15-minute window count as clear.

> ⚠️ **Operational consequence:** in the Strategy Tester the calendar database is usually empty, so gate 1 fails on every bar and the backtest takes zero trades. That is D3 behaving correctly, not a bug. Sync the calendar in the live terminal, or set `InpUseNewsFilter = false` for the run and accept that gate 1 went untested — see §4.6.

### 4.4 Symbol handling: one instance per chart

The spec is a six-symbol scanner with a resolver (§13.5). **The operator chose one EA instance per chart**, so the chart's symbol *is* the resolution and the alias/suffix search is unnecessary. The spec's **post-resolution validation is implemented** in `StartupValidate()`: Market Watch selectability, non-zero tick value / tick size / volume min / step, `SYMBOL_TRADE_MODE_FULL`, and ≥300 closed M5 bars. Any failure blocks trading for that instance while others keep running.

Set `InpMaxSpreadATRMult` per symbol class: **0.15** for gold and indices, **0.25** for crypto (spec §20 `symbols.yaml`). Set `InpVWAPAnchor` to `ANCHOR_BROKER_DAY` for indices, `ANCHOR_SYDNEY_FIXED` (hour 10) for XAUUSD, BTCUSD and ETHUSD.

### 4.5 Smaller notes

- **Gate 6 shapes.** Ch.7 names three shapes (wick / engulfing / pin); the spec accepts only pin and engulfing and bans doji. The spec's stricter definition is implemented. A plain long wick that is not 2× the body and does not close in the top third will **not** trigger — this is narrower than a literal reading of Ch.7 and will reduce signal count.
- **Telegram** is implemented but **off by default**; enabling it requires whitelisting `https://api.telegram.org` in Tools → Options → Expert Advisors.
- **BBWP / COMPRESSION / EXPANSION** regimes are not implemented — spec §8 marks them not required for S1 v1.
- **DISAGREE ⇒ no trade.** The Ch.15 "half-size S1 at 3SD only" variant is deliberately out of scope for v1, exactly as the spec directs.

### 4.6 Input surface reduced to 14, and two filters made switchable

**Operator request, 14 August 2026.** The EA originally exposed ~45 inputs. Every value the book *fixes* is now a `const` in the source under a `BOOK CONSTANTS` banner — the 2SD band, ADX 20/25, CHOP 61.8, RVOL 1.2, 0.8×ATR, the 0.3×ATR band offset, 75/25 split, −2R / two losses, 3R portfolio, 3 trades, 6-bar stall, 10-bar time stop, and the Asia block and hard-flat times.

This is **more** spec-faithful, not less. Spec §19 names the operator relaxing a threshold as the failure mode with no technical fix, and its defence is that thresholds live in version-controlled files so every change is a dated commit. Inputs on a live chart are the opposite of that. As constants they can still be changed — but only in the source, in a commit.

Two filters were made switchable at the operator's request, and both are **rule changes**, recorded as such:

| Input | Effect when off | What it costs |
|---|---|---|
| `InpUseNewsFilter = false` | Gate 1 returns **NA** | Entries can land inside a red-folder release. Ch.7 names "fading a news impulse" as a failure mode — a CPI candle through the band is repricing, not exhaustion. |
| `InpUseSessionFilter = false` | Gate 2 returns **NA** (weekends still veto), **the 16:45 hard flat is disabled**, frequency cap becomes per-day | Ch.7's closing box states that outside the Asian rotation S1 "is not a strategy at all". The London and NY opens are where band-fading gets run over. |

Neither switch can hide itself: the gate reports `NA` rather than `PASS`, `news_filter=OFF` / `session_filter=OFF` is written to every journal row, and a `RULE CHANGE` line prints at init. Gates 3–9 have no off switch.

The removed `InpTesterAssumeNewsClear` is no longer needed — `InpUseNewsFilter = false` covers the backtest case honestly, and unlike the old input it is visible in the journal.

## 5 · Known gaps — what is NOT done

1. **No automated test suite.** Spec §17 requires tests-first with 100% coverage on gates, risk and clock, and golden-vector validation of the indicators. MQL5 has no pytest equivalent in this repo. **Substitute, and it is weaker:** Strategy Tester visual mode plus the journal's `observed` fields. Before `InpExecute = true`, manually verify at minimum: the clock (that 11:30 Sydney is the first evaluated bar, across a DST boundary), VWAP matching TradingView on the same symbol/session to within a tick, and the Figure 7.3 band-walk case vetoing at gate 3 or 4.
2. **Not compiled.** This environment has no MQL5 compiler. Brace, parenthesis and bracket balance were verified programmatically and every unresolved symbol is a `CTrade` member, but **compilation must be confirmed in MetaEditor (F7)**. Expect minor fixes at most.
3. **Not backtested.** No performance claim is made or implied.
4. **Journal is CSV, not JSONL.** Spec §15 asks for append-only JSONL plus a CSV export; only the CSV exists. All required fields are present.
5. **No `report` CLI** for the three Ch.7 benchmarks (win rate ≥ 55%, expectancy ≥ +0.15R, no loss worse than −1.2R). Compute them from the CSV in a spreadsheet for now.

## 6 · Definition of done before `InpExecute = true`

Straight from spec §18, unchanged:

1. Twenty consecutive shadow-mode evaluations journalled with correct gate attribution.
2. Zero timezone errors across a DST boundary.
3. A deliberate terminal kill mid-position leaves the broker-side stop intact.
4. A manual spot-check of five random no-trade bars where the gate the EA blamed is the gate you would have blamed reading the chart.

Only after all four does flipping the flag become a conversation.

---

*Educational software. Not financial advice. The 20-trade paper contract exists because your own journal — not this document, not the spec, and not the book — is the only evidence that matters.*
