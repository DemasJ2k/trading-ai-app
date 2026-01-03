export type MarketType = "forex" | "metals" | "crypto" | "stocks";

export type Timeframe =
  | "1min"
  | "5min"
  | "15min"
  | "30min"
  | "1hour"
  | "4hour"
  | "1day"
  | "1week"
  | "1month";

export interface Candlestick {
  timestamp: number;
  open: number;
  high: number;
  low: number;
  close: number;
  volume: number;
}

export interface MarketData {
  symbol: string;
  marketType: MarketType;
  timeframe: Timeframe;
  candles: Candlestick[];
  from: string;
  to: string;
}

export interface MarketSymbol {
  symbol: string;
  name: string;
  marketType: MarketType;
  exchange?: string;
}

