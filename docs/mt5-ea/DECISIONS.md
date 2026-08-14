# Decision Log — US30 MT5 EA Program

*Owned by project-director. Every material change to strategy rules, risk limits, or architecture gets a dated entry.*

## 2026-07-14 — D1: Program kickoff, strategy archetype
- **Decision:** Trend-following pullback with strict D1→H4→H1 hierarchy; long-biased, shorts behind a flag (off by default). Mean-reversion and scalping rejected for this program.
- **Why:** Matches the 2–3 trades/week and drawdown brief; exploits US30's trending, long-biased, session-driven character. See `RESEARCH.md` §3.

## 2026-07-14 — D2: Risk framework
- **Decision:** 1% risk/trade (0.25–2% clamp), ATR+structure stops, 2R target, BE at 1R, ATR trail at 1.5R, 2% daily halt, 8% max-DD halt, max 3 entries/week, 1 position.
- **Why:** Keeps a buffer under standard prop-firm 5%/10% limits; two full losses trigger the daily stand-down. See `RESEARCH.md` §5.

## 2026-07-14 — D3: Hard bans
- **Decision:** No martingale, grid, averaging down, stop widening, or stop-less trading — ever, regardless of backtest results.
- **Why:** These are the dominant failure modes of retail index EAs and are incompatible with drawdown limits.

## 2026-07-14 — D4: Governance
- **Decision:** Five managerial agents (`.claude/agents/`): project-director, strategy-research-manager, risk-manager, mql5-dev-manager, validation-qa-manager. Risk-manager holds veto on risk-affecting changes; validation gate required before demo/live.

## 2026-08-14 — D5: S1 EA — platform, and four operator rulings
- **Context:** operator supplied *The Trading Mentorship* and the *S1 Autotrader Build Specification v1.0* and asked for an EA implementing Strategy S1 that obeys the Ch.7 checklist.
- **D5.1 Platform:** MQL5 EA, not the Python service the spec describes (spec §14.4 explicitly rejects the compiled-EA architecture). Every *trading rule* in the spec is implemented unchanged; only the host differs. Cost: the spec's tests-first requirement (§17) has no MQL5 equivalent.
- **D5.2 Gate 8 stop direction:** spec §11 pseudocode `max()` contradicts the book's "whichever is FURTHER" (Ch.7 r7). Implemented **both**, input-switchable, defaulting to the book. The rule in force is written to every journal row.
- **D5.3 News source:** MT5 built-in economic calendar instead of the ForexFactory JSON feed. The spec's safety property is preserved by a ±7-day liveness probe — an empty calendar is never read as "no news"; it returns FAIL.
- **D5.4 Symbol scope:** one EA instance per chart. Cross-symbol state (−2R daily stop, 3R portfolio ceiling) shared via terminal global variables.
- **Ships in shadow mode** (`InpExecute = false`, directive D5) and stays there until the four conditions in `S1_EA_SPEC_COMPLIANCE.md` §6 are satisfied.

## 2026-08-14 — D6: S1 EA — input surface cut to 14, two filters made switchable
- **Decision:** every value the book fixes becomes a `const` under a `BOOK CONSTANTS` banner; only 14 inputs remain (mode, risk, two filter switches, broker GMT offset, three per-symbol settings, the stop-rule variant, and diagnostics).
- **Why:** spec §19 names operator threshold-relaxation as the failure with no technical fix, and its defence is version-controlled thresholds. Live-chart inputs are the opposite of that. Constants can still be changed — but only in a commit.
- **Operator request:** `InpUseNewsFilter` and `InpUseSessionFilter` allow gates 1 and 2 to be switched off (session-off also disables the 16:45 hard flat and turns the frequency cap into a daily cap). Both are rule changes and are recorded as such: the gate reports `NA` not `PASS`, the journal carries `news_filter=OFF` / `session_filter=OFF` on every row, and a `RULE CHANGE` line prints at init. Gates 3–9 have no off switch.
- **Clock:** UTC is now derived from `InpBrokerGMTOffset` rather than `TimeGMT()`, which is not modelled in the Strategy Tester and silently returned server time — shifting the whole trading window. `InpTesterAssumeNewsClear` removed as redundant.
