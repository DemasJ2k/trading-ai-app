# MT5 Expert Advisors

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
