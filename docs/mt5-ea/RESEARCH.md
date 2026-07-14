# US30 MT5 EA — Research Notes

*Prepared July 2026. Feeds `US30_EA_SPEC.md`. Owned by strategy-research-manager; validation protocol owned by validation-qa-manager.*

## 1. Goal restated

Build a MetaTrader 5 Expert Advisor for **US30 (Dow Jones 30 CFD)** that:

- Uses **D1, H4, and H1** together (multi-timeframe, not three separate systems).
- Produces **2–3 trades per week** on average.
- Keeps drawdown manageable (target: ≤2% daily loss, ≤8–10% max drawdown at 1% risk/trade) — compatible with typical prop-firm limits of 5% daily / 10% max.

## 2. What US30 is like as an instrument

- **Session structure matters.** US30 CFDs trade nearly 24/5, but real liquidity follows the NYSE cash session (09:30–16:00 ET). Pre-market and after-market have thin volume and materially wider spreads. Peak volatility windows are the **open (≈09:30–11:30 ET)** and the **last hour (15:00–16:00 ET)**; Thursdays and Tuesdays run above the ~1.2% average daily range. An EA should only *initiate* trades in liquid hours.
- **Structurally long-biased and strongly trending** at higher timeframes (it's a price-weighted large-cap equity index in a market with a long-run upward drift). Shorts are harder: bear moves are sharp but brief.
- **Gap risk.** US30 gaps over weekends and around major releases (FOMC, CPI, NFP, big earnings clusters). Stops can slip through gaps, so risk sizing must assume occasional worse-than-SL fills, and holding into high-impact events should be avoided or de-risked.
- **Spread behavior.** Spreads spike at the cash open and around news — a fixed "max spread" entry filter is standard practice for index EAs.

## 3. Strategy style: what fits the brief

Three archetypes were considered:

| Archetype | Trade frequency | Fit |
|---|---|---|
| Scalping (M1–M15) | 5–30/day | ❌ Wrong timeframes, spread-sensitive, prop-firm-hostile |
| Mean reversion (H1/D1) | ~1/day | ⚠️ Works on equity indices (daily negative autocorrelation since late-1990s), but fails hard in strong trends and trades too often for the brief |
| **Trend-following pullback (D1 bias → H4 setup → H1 entry)** | **2–4/week** | ✅ Matches frequency target, exploits US30's trending/long-biased nature, natural drawdown control via higher-TF filter |

**Chosen: trend-following pullback with strict multi-timeframe hierarchy.** Research consensus on multi-timeframe EAs: the higher timeframe sets direction, the lower timeframe only times the entry, all enabled filters must agree, and each added filter trades signal frequency for quality — which is exactly the lever we use to hit 2–3 trades/week. Trend-following win rates of 35–45% are normal; the system must therefore be profitable at ~40% win rate via ≥2R average winners.

## 4. Multi-timeframe engineering notes (MQL5)

- Run signal logic **once per closed H1 bar** (new-bar detection), never on raw ticks — bar-based indicators evaluated intra-bar cause non-deterministic, repainting behavior. Risk guards (drawdown halts, trailing) are the only every-tick logic.
- Higher-timeframe values via indicator handles created in `OnInit` + `CopyBuffer`; a shift on H4/D1 is relative to *that* timeframe's bars. Always use closed bars (shift ≥ 1) for signals.
- Broker US30 contract specs (tick size/value, min lot, stops level) vary — sizing must be computed from `SYMBOL_TRADE_TICK_VALUE`/`TICK_SIZE`, not hardcoded.

## 5. Risk & drawdown framework (prop-firm compatible)

Standard prop-firm limits are 5% daily / 10% max drawdown, with static vs **trailing** high-water-mark variants — a serious EA hard-codes its own tighter guards rather than relying on the firm's breach:

- Risk **1% per trade** (0.25–2% range). With a 2% daily halt this allows two full losses before the EA stands down for the day, keeping a wide buffer under a 5% firm limit.
- **ATR-based stops** (structure + 1.5×ATR(14,H4)) so risk adapts to volatility; lot size derived from stop distance.
- **Daily loss halt (2%) and max-DD halt (8%)** implemented as every-tick, hard-coded checks that flatten and disable — not soft settings.
- **News blackout windows** (FOMC/CPI/NFP): no new entries near releases; ATR on news days runs 1.5–2.5× normal.

## 6. Validation: how we'll know it's good

- Backtest on **"Every tick based on real ticks"**, realistic spread/commission, ≥5 years of US30 including 2020 and 2022 regimes.
- **Walk-forward / IS-OOS split** (optimize ≤2–3 parameters on ~70%, hold out ~30%); walk-forward efficiency ≥0.5–0.7 required. Prefer parameter plateaus over peaks.
- Robustness battery: 2× spread stress, delayed-entry stress, Monte Carlo reshuffle of trades, per-year P&L breakdown.
- Gate for demo: PF ≥ 1.4 after costs, max DD ≤ 10%, ≥100 trades, 1.5–4 trades/week. Then 4–8 weeks demo forward test before live.

## 7. Key design decisions carried into the spec

1. **Long-biased by default**: shorts available behind an input flag with a stricter D1 filter, off by default.
2. **One position at a time, max 3 entries/week** — enforced in code, guaranteeing the frequency/drawdown profile.
3. **Session filter**: entries only 09:35–11:30 and 15:00–15:45 ET equivalents (broker-server-time inputs), never pre/after-market.
4. **No grid/martingale/averaging — hard ban** (top cause of blown index EAs).
5. Time-window news filter first; MQL5 economic-calendar integration as a later milestone.

## Sources

- [Vantage — How to Trade US30 (Dow Jones) Index CFDs](https://www.vantagemarkets.com/academy/how-to-trade-us30/)
- [FXTradinger — What Time Is US30 Most Volatile?](https://fxtradinger.com/us30-most-volatile-time/)
- [Traders Union — US30 Trading Hours](https://tradersunion.com/interesting-articles/stock-indices-what-are-stock-indices-and-how-to-trade-them-on-forex/us30-market-hours/)
- [EBC — US30 Index Explained: Components, Strategy & How to Trade](https://www.ebc.com/forex/us-index-explained-components-strategy-and-amp-how-to-trade)
- [MQL5 Forum — Using multiple time frames to improve trend detection](https://www.mql5.com/en/forum/344065)
- [MQL5 Articles — Extending a Liquidity Strategy with Trend Filters](https://www.mql5.com/en/articles/21133)
- [MQL5 Articles — Wizard Techniques Part 25: Multi-Timeframe Testing and Trading](https://www.mql5.com/en/articles/15185)
- [Price Action Lab — Trend-Following and Mean-Reversion are Complementary](https://www.priceactionlab.com/Blog/2024/05/trend-following-mean-reversion/)
- [QuantifiedStrategies — Mean Reversion Trading Strategies](https://www.quantifiedstrategies.com/mean-reversion-trading-strategy/)
- [The5ers — Prop Firm Drawdown Rules Explained: Daily vs Max (2026)](https://the5ers.com/prop-firm-drawdown-rules-explained-daily-max-and-trailing-limits-in-2026/)
- [MQL5 Blogs — Prop Firm EAs: What the Code Behind Top-Passing Systems Reveals](https://www.mql5.com/en/blogs/post/768834)
- [NYC Servers — Prop Firm Daily Drawdown Rules](https://newyorkcityservers.com/blog/prop-firm-daily-drawdown-rules)
- [AlfaTactix — MT5 Strategy Tester Guide: Backtest, Optimize, Forward Test](https://alfatactix.com/academy/mql5-ea/backtest-ea-mt5-strategy-tester)
- [MQL5 Blogs — Walk-Forward Testing: Avoiding Over-Optimized Strategies](https://www.mql5.com/en/blogs/post/772184)
- [MQL5 Forum — Optimisation robustness and avoiding overfitting MT5](https://www.mql5.com/en/forum/459197)
