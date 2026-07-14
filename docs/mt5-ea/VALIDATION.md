# Validation Status — US30 TrendPullback EA

*Owned by validation-qa-manager. No build reaches demo without a PASS here; no build reaches live without a demo forward test inside the Monte Carlo envelope.*

## Gate thresholds (demo gate)

| Metric | Threshold |
|---|---|
| Data | ≥5 years US30, "Every tick based on real ticks", realistic spread+commission, incl. 2020 & 2022 |
| Profit factor (after costs) | ≥ 1.4 |
| Max drawdown @1% risk | ≤ 10% |
| Trade count | ≥ 100 |
| Frequency | 1.5–4 trades/week average |
| Largest single loss | ≤ 2R |
| 2× spread stress | still profitable |
| Walk-forward efficiency (OOS/IS) | ≥ 0.5 |
| Yearly P&L | no single year > 50% of total profit |

## Protocol

1. IS/OOS split ~70/30; optimize only `SL_ATR_Mult`, `TP_RMultiple`, `SetupExpiryH4Bars`; prefer plateaus.
2. Robustness battery: 2× spread, 1-bar delayed entry, Monte Carlo trade reshuffle (record 95th-percentile DD), per-year breakdown.
3. Record git commit hash of the tested build with every report.

## Results

| Date | Build (commit) | Data window | Verdict | Notes |
|---|---|---|---|---|
| — | v1.00 (this branch) | — | **NEEDS-DATA** | Not yet backtested. Requires MT5 terminal with US30 real-tick history. Next step: compile in MetaEditor, run M2 battery. |
