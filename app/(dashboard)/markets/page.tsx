"use client";

import { useState } from "react";
import MarketSelector from "@/components/markets/MarketSelector";
import CandlestickChart from "@/components/markets/CandlestickChart";
import MarketAnalysis from "@/components/markets/MarketAnalysis";
import { MarketType, Timeframe, MarketData } from "@/lib/markets/types";
import { transformCandlesForChart } from "@/lib/markets/transformers";

export default function MarketsPage() {
  const [marketData, setMarketData] = useState<MarketData | null>(null);
  const [loading, setLoading] = useState(false);

  const handleLoadChart = async (
    symbol: string,
    marketType: MarketType,
    timeframe: Timeframe
  ) => {
    setLoading(true);
    try {
      const to = new Date();
      const from = new Date();
      from.setDate(from.getDate() - 30); // Last 30 days

      const response = await fetch(
        `/api/markets/data?symbol=${symbol}&marketType=${marketType}&timeframe=${timeframe}&from=${from.toISOString()}&to=${to.toISOString()}`
      );

      const data = await response.json();

      if (response.ok) {
        setMarketData(data.data);
      } else {
        alert(data.error || "Failed to load market data");
      }
    } catch (error) {
      console.error("Error loading market data:", error);
      alert("Failed to load market data");
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-3xl font-bold">Markets</h1>
        <p className="text-muted-foreground mt-2">
          Analyze Forex, Metals, Crypto, and Stocks markets
        </p>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <div>
          <MarketSelector onSelect={handleLoadChart} />
        </div>

        <div className="lg:col-span-2 space-y-6">
          {loading && <div>Loading chart data...</div>}
          {marketData && (
            <>
              <div className="p-4 bg-card rounded-lg border border-border">
                <CandlestickChart
                  data={transformCandlesForChart(marketData.candles)}
                  height={500}
                />
              </div>
              <MarketAnalysis data={marketData} />
            </>
          )}
          {!loading && !marketData && (
            <div className="text-center py-12 text-muted-foreground">
              Select a market and timeframe to view the chart
            </div>
          )}
        </div>
      </div>
    </div>
  );
}

