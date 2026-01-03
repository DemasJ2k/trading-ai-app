import { MarketType, Timeframe, Candlestick, MarketData } from "./types";

const POLYGON_BASE_URL = "https://api.polygon.io";

interface PolygonAggregateResponse {
  results: Array<{
    t: number;
    o: number;
    h: number;
    l: number;
    c: number;
    v: number;
  }>;
  resultsCount: number;
}

export class PolygonClient {
  private apiKey: string;

  constructor(apiKey?: string) {
    this.apiKey = apiKey || process.env.POLYGON_API_KEY || "";
    if (!this.apiKey) {
      throw new Error("Polygon API key is required");
    }
  }

  private getTickerPrefix(marketType: MarketType): string {
    switch (marketType) {
      case "forex":
        return "C:";
      case "crypto":
        return "X:";
      case "stocks":
        return "";
      case "metals":
        return "X:";
      default:
        return "";
    }
  }

  private formatSymbol(symbol: string, marketType: MarketType): string {
    const prefix = this.getTickerPrefix(marketType);
    return `${prefix}${symbol}`;
  }

  private polygonTimeframeToMultiplier(timeframe: Timeframe): {
    multiplier: number;
    timespan: string;
  } {
    const mapping: Record<Timeframe, { multiplier: number; timespan: string }> = {
      "1min": { multiplier: 1, timespan: "minute" },
      "5min": { multiplier: 5, timespan: "minute" },
      "15min": { multiplier: 15, timespan: "minute" },
      "30min": { multiplier: 30, timespan: "minute" },
      "1hour": { multiplier: 1, timespan: "hour" },
      "4hour": { multiplier: 4, timespan: "hour" },
      "1day": { multiplier: 1, timespan: "day" },
      "1week": { multiplier: 1, timespan: "week" },
      "1month": { multiplier: 1, timespan: "month" },
    };
    return mapping[timeframe];
  }

  async getAggregates(
    symbol: string,
    marketType: MarketType,
    timeframe: Timeframe,
    from: Date,
    to: Date,
    limit: number = 5000
  ): Promise<Candlestick[]> {
    const formattedSymbol = this.formatSymbol(symbol, marketType);
    const { multiplier, timespan } = this.polygonTimeframeToMultiplier(timeframe);

    const fromStr = Math.floor(from.getTime() / 1000).toString();
    const toStr = Math.floor(to.getTime() / 1000).toString();

    const url = `${POLYGON_BASE_URL}/v2/aggs/ticker/${formattedSymbol}/range/${multiplier}/${timespan}/${fromStr}/${toStr}?adjusted=true&sort=asc&limit=${limit}&apiKey=${this.apiKey}`;

    try {
      const response = await fetch(url);
      if (!response.ok) {
        throw new Error(`Polygon API error: ${response.statusText}`);
      }

      const data: PolygonAggregateResponse = await response.json();

      if (!data.results || data.results.length === 0) {
        return [];
      }

      return data.results.map((result) => ({
        timestamp: result.t,
        open: result.o,
        high: result.h,
        low: result.l,
        close: result.c,
        volume: result.v,
      }));
    } catch (error) {
      throw new Error(
        `Failed to fetch market data: ${error instanceof Error ? error.message : "Unknown error"}`
      );
    }
  }

  async getMarketData(
    symbol: string,
    marketType: MarketType,
    timeframe: Timeframe,
    from: Date,
    to: Date
  ): Promise<MarketData> {
    const candles = await this.getAggregates(symbol, marketType, timeframe, from, to);

    return {
      symbol,
      marketType,
      timeframe,
      candles,
      from: from.toISOString(),
      to: to.toISOString(),
    };
  }

  async getLatestQuote(symbol: string, marketType: MarketType): Promise<{
    bid: number;
    ask: number;
    last: number;
  }> {
    const formattedSymbol = this.formatSymbol(symbol, marketType);
    const url = `${POLYGON_BASE_URL}/v2/last/nbbo/${formattedSymbol}?apiKey=${this.apiKey}`;

    try {
      const response = await fetch(url);
      if (!response.ok) {
        throw new Error(`Polygon API error: ${response.statusText}`);
      }

      const data = await response.json();

      if (data.status === "OK" && data.results) {
        return {
          bid: data.results.p || data.results.b || 0,
          ask: data.results.p || data.results.a || 0,
          last: data.results.p || 0,
        };
      }

      throw new Error("Invalid response from Polygon API");
    } catch (error) {
      throw new Error(
        `Failed to fetch quote: ${error instanceof Error ? error.message : "Unknown error"}`
      );
    }
  }
}

