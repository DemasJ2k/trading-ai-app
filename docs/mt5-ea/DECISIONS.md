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
