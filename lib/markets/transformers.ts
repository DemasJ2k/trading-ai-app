import { Candlestick } from "./types";

export function transformCandlesForChart(candles: Candlestick[]): Array<{
  time: number;
  open: number;
  high: number;
  low: number;
  close: number;
  volume: number;
}> {
  return candles.map((candle) => ({
    time: candle.timestamp / 1000,
    open: candle.open,
    high: candle.high,
    low: candle.low,
    close: candle.close,
    volume: candle.volume,
  }));
}

export function calculateIndicators(candles: Candlestick[]): {
  sma20: number[];
  sma50: number[];
  ema12: number[];
  ema26: number[];
  rsi: number[];
} {
  const closes = candles.map((c) => c.close);
  const sma20 = calculateSMA(closes, 20);
  const sma50 = calculateSMA(closes, 50);
  const ema12 = calculateEMA(closes, 12);
  const ema26 = calculateEMA(closes, 26);
  const rsi = calculateRSI(closes, 14);

  return {
    sma20,
    sma50,
    ema12,
    ema26,
    rsi,
  };
}

export function calculateSMA(values: number[], period: number): number[] {
  const sma: number[] = [];
  for (let i = 0; i < values.length; i++) {
    if (i < period - 1) {
      sma.push(NaN);
    } else {
      const sum = values.slice(i - period + 1, i + 1).reduce((a, b) => a + b, 0);
      sma.push(sum / period);
    }
  }
  return sma;
}

function calculateEMA(values: number[], period: number): number[] {
  const ema: number[] = [];
  const multiplier = 2 / (period + 1);

  let sum = 0;
  for (let i = 0; i < period && i < values.length; i++) {
    sum += values[i];
  }
  const firstEMA = sum / Math.min(period, values.length);
  ema.push(firstEMA);

  for (let i = 1; i < values.length; i++) {
    const currentEMA = (values[i] - ema[i - 1]) * multiplier + ema[i - 1];
    ema.push(currentEMA);
  }

  return ema;
}

function calculateRSI(values: number[], period: number = 14): number[] {
  const rsi: number[] = [];
  const gains: number[] = [];
  const losses: number[] = [];

  for (let i = 1; i < values.length; i++) {
    const change = values[i] - values[i - 1];
    gains.push(change > 0 ? change : 0);
    losses.push(change < 0 ? Math.abs(change) : 0);
  }

  let avgGain = 0;
  let avgLoss = 0;

  for (let i = 0; i < period && i < gains.length; i++) {
    avgGain += gains[i];
    avgLoss += losses[i];
  }

  avgGain /= Math.min(period, gains.length);
  avgLoss /= Math.min(period, losses.length);

  for (let i = 0; i < period - 1 && i < values.length - 1; i++) {
    rsi.push(NaN);
  }

  for (let i = period - 1; i < gains.length; i++) {
    if (i > period - 1) {
      avgGain = (avgGain * (period - 1) + gains[i]) / period;
      avgLoss = (avgLoss * (period - 1) + losses[i]) / period;
    }

    const rs = avgLoss === 0 ? 100 : avgGain / avgLoss;
    const rsiValue = 100 - 100 / (1 + rs);
    rsi.push(rsiValue);
  }

  rsi.unshift(NaN);

  return rsi;
}

export function detectOrderBlocks(candles: Candlestick[]): Array<{
  index: number;
  type: "bullish" | "bearish";
  high: number;
  low: number;
}> {
  const orderBlocks: Array<{
    index: number;
    type: "bullish" | "bearish";
    high: number;
    low: number;
  }> = [];

  for (let i = 1; i < candles.length - 1; i++) {
    const prev = candles[i - 1];
    const current = candles[i];
    const next = candles[i + 1];

    if (
      current.close < current.open &&
      next.close > next.open &&
      next.close > current.high
    ) {
      orderBlocks.push({
        index: i,
        type: "bullish",
        high: current.high,
        low: current.low,
      });
    }

    if (
      current.close > current.open &&
      next.close < next.open &&
      next.close < current.low
    ) {
      orderBlocks.push({
        index: i,
        type: "bearish",
        high: current.high,
        low: current.low,
      });
    }
  }

  return orderBlocks;
}

export function detectFairValueGaps(candles: Candlestick[]): Array<{
  index: number;
  type: "bullish" | "bearish";
  high: number;
  low: number;
}> {
  const fvgs: Array<{
    index: number;
    type: "bullish" | "bearish";
    high: number;
    low: number;
  }> = [];

  for (let i = 1; i < candles.length - 1; i++) {
    const prev = candles[i - 1];
    const next = candles[i + 1];

    if (prev.low > next.high) {
      fvgs.push({
        index: i,
        type: "bullish",
        high: prev.low,
        low: next.high,
      });
    }

    if (prev.high < next.low) {
      fvgs.push({
        index: i,
        type: "bearish",
        high: next.low,
        low: prev.high,
      });
    }
  }

  return fvgs;
}

