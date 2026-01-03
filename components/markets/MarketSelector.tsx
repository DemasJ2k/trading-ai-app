"use client";

import { useState } from "react";
import { MarketType, Timeframe } from "@/lib/markets/types";

interface MarketSelectorProps {
  onSelect: (symbol: string, marketType: MarketType, timeframe: Timeframe) => void;
}

const MARKET_SYMBOLS: Record<MarketType, string[]> = {
  forex: ["EURUSD", "GBPUSD", "USDJPY", "AUDUSD", "USDCAD"],
  metals: ["XAUUSD", "XAGUSD", "XPTUSD"],
  crypto: ["BTCUSD", "ETHUSD", "BNBUSD", "ADAUSD"],
  stocks: ["AAPL", "MSFT", "GOOGL", "AMZN", "TSLA"],
};

const TIMEFRAMES: Timeframe[] = [
  "1min",
  "5min",
  "15min",
  "30min",
  "1hour",
  "4hour",
  "1day",
];

export default function MarketSelector({ onSelect }: MarketSelectorProps) {
  const [marketType, setMarketType] = useState<MarketType>("forex");
  const [symbol, setSymbol] = useState("");
  const [timeframe, setTimeframe] = useState<Timeframe>("1hour");

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (symbol) {
      onSelect(symbol, marketType, timeframe);
    }
  };

  return (
    <form onSubmit={handleSubmit} className="space-y-4 p-4 bg-card rounded-lg border border-border">
      <div>
        <label className="block text-sm font-medium mb-2">Market Type</label>
        <select
          value={marketType}
          onChange={(e) => {
            setMarketType(e.target.value as MarketType);
            setSymbol("");
          }}
          className="w-full px-3 py-2 border border-input rounded-md bg-background"
        >
          <option value="forex">Forex</option>
          <option value="metals">Metals</option>
          <option value="crypto">Crypto</option>
          <option value="stocks">Stocks</option>
        </select>
      </div>

      <div>
        <label className="block text-sm font-medium mb-2">Symbol</label>
        <select
          value={symbol}
          onChange={(e) => setSymbol(e.target.value)}
          className="w-full px-3 py-2 border border-input rounded-md bg-background"
          required
        >
          <option value="">Select a symbol</option>
          {MARKET_SYMBOLS[marketType].map((sym) => (
            <option key={sym} value={sym}>
              {sym}
            </option>
          ))}
        </select>
      </div>

      <div>
        <label className="block text-sm font-medium mb-2">Timeframe</label>
        <select
          value={timeframe}
          onChange={(e) => setTimeframe(e.target.value as Timeframe)}
          className="w-full px-3 py-2 border border-input rounded-md bg-background"
        >
          {TIMEFRAMES.map((tf) => (
            <option key={tf} value={tf}>
              {tf}
            </option>
          ))}
        </select>
      </div>

      <button
        type="submit"
        className="w-full py-2 px-4 bg-primary text-primary-foreground rounded-md hover:bg-primary/90"
      >
        Load Chart
      </button>
    </form>
  );
}

