# US30 TrendPullback EA — Strategy Specification v1.0

*Implements the conclusions of `RESEARCH.md`. This document is the single source of truth for the EA's rules; `mt5/Experts/US30_TrendPullback_EA.mq5` must match it 1:1.*

| | |
|---|---|
| Symbol | US30 (broker name varies: US30, US30.cash, DJ30, WS30 — input) |
| Chart timeframe | H1 (EA attaches to H1; reads H4 and D1 internally) |
| Style | Trend-following pullback swing |
| Target frequency | 2–3 trades/week (hard cap 3 new entries/week) |
| Positions | Max 1 open at a time |
| Direction | Long-biased; shorts optional via input (default OFF) |

## 1. Multi-timeframe hierarchy

### D1 — Bias (evaluated on last closed D1 bar)
LONG bias requires **all**:
- Close[1] > EMA(50) on D1
- EMA(50)[1] > EMA(50)[3] (rising)
- ADX(14)[1] ≥ 20 (trend has energy)

SHORT bias (only if `AllowShorts=true`) requires all mirrored conditions **plus** ADX(14)[1] ≥ 25 (stricter, because US30 is long-biased).

No bias ⇒ no new trades. Existing positions are managed to completion regardless.

### H4 — Setup (evaluated on last closed H4 bar)
A LONG setup is *armed* when, with D1 LONG bias:
- Low of a closed H4 bar has touched the pullback zone: between EMA(20) and EMA(50) on H4 (zone = [min(EMA20,EMA50) − 0.25×ATR(14,H4), max(EMA20,EMA50)]), **and**
- RSI(14, H4)[1] < 55 at some bar of the pullback (pullback is real, not just drift), **and**
- H4 close has not closed below EMA(50) − 1.0×ATR(14,H4) (trend not broken).

The setup stays armed for **12 H4 bars** (2 trading days), then expires. Shorts mirror.

### H1 — Trigger (evaluated once per closed H1 bar)
With an armed LONG setup, enter at market when:
- H1 bar closes **above the high of the prior H1 bar**, and that closing bar is bullish (close > open) — a simple momentum-shift/structure-break confirmation, **and**
- Close[1] > EMA(20, H1)[1] (short-term momentum agrees), **and**
- All risk/session filters below pass.

## 2. Filters (all must pass at entry)

1. **Session window** (broker server time inputs, defaults assume GMT+2/+3 server ≈ ET+7): entries only inside window A (cash open + first 2h) and window B (power hour, ends 15 min before close). Defaults: `16:35–18:30` and `22:00–22:45` server time. **Set to your broker's server clock.**
2. **Spread filter:** current spread ≤ `MaxSpreadPoints` (default 600 points = 6.0 index points; tune to broker).
3. **News blackout:** no entries within `NewsBlockMinBefore` (default 15) / `NewsBlockMinAfter` (default 15) of manually configured blackout times (inputs for up to daily event windows; economic-calendar API integration is milestone M4).
4. **Frequency guard:** < 3 entries opened in the current ISO week; no open position.
5. **Friday guard:** optional `CloseBeforeWeekend` (default true): no new entries after Friday window A; flatten all at Friday `WeekendCloseHour` (default 22:30 server).

## 3. Risk & money management (risk-manager owned)

| Rule | Value (default) | Input |
|---|---|---|
| Risk per trade | 1.0% equity | `RiskPercent` (0.25–2.0 hard-clamped) |
| Initial SL | min(swing low of last 6 H1 bars, entry − 1.5×ATR(14,H4)); shorts mirrored | `SL_ATR_Mult` |
| Take profit | 2.0R | `TP_RMultiple` |
| Break-even | at +1.0R, SL → entry + spread buffer | `BE_TriggerR` |
| Trailing | after +1.5R, trail at 1.0×ATR(14,H1) behind price, every tick, never backwards | `Trail_ATR_Mult` |
| Daily loss halt | −2.0% vs day-start equity ⇒ flatten + no entries until next day | `DailyLossHaltPct` |
| Max DD halt | −8.0% vs equity high-water mark ⇒ flatten + EA disabled (manual re-enable) | `MaxDDHaltPct` |
| Lot sizing | riskMoney / (slDistance/tickSize × tickValue), normalized to volume step, clamped to symbol min/max | — |

Hard bans (enforced by code review, not inputs): martingale, grid, averaging down, stop widening, trading without SL.

## 4. Expected profile (to be confirmed by validation gate)

- Win rate ~40–50%, average winner ≥ 2R ⇒ positive expectancy at PF ≥ 1.4.
- 2 losses in a day = daily halt (2 × 1% = 2%). 8 consecutive full losses = max-DD halt. Longest realistic losing streak at 45% win rate over 150 trades ≈ 7–9 — the 8% halt is deliberately at that boundary; validation must confirm via Monte Carlo.

## 5. Milestones

- **M1 (this branch):** spec + EA v1 code, compiles in MetaEditor, correct on visual backtest.
- **M2:** backtest battery per `validation-qa-manager` protocol (5y real ticks, IS/OOS split), parameter plateau study on `SL_ATR_Mult`, `TP_RMultiple`, setup-expiry only.
- **M3:** 4–8 week demo forward test; compare against Monte Carlo envelope.
- **M4:** MQL5 economic-calendar news filter; optional prop-firm rule packs (static vs trailing DD models).
- **M5:** go/no-go for live/funded account (project-director decision with risk-manager + validation-qa-manager sign-off).

## 6. Open questions for the user

1. Which broker (exact US30 symbol name, server timezone, contract size) will this run on?
2. Personal account or prop-firm challenge (which firm — determines DD model: static vs trailing)?
3. Account size and appetite: keep 1% default risk, or run more conservative (0.5%)?
4. Should shorts be enabled from the start, or after the long-only version validates?
