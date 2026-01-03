"use client";

import { MarketData } from "@/lib/markets/types";
import { detectOrderBlocks, detectFairValueGaps } from "@/lib/markets/transformers";

interface MarketAnalysisProps {
  data: MarketData;
}

export default function MarketAnalysis({ data }: MarketAnalysisProps) {
  const orderBlocks = detectOrderBlocks(data.candles);
  const fvgs = detectFairValueGaps(data.candles);

  return (
    <div className="space-y-4 p-4 bg-card rounded-lg border border-border">
      <h3 className="text-lg font-semibold">Market Analysis</h3>

      <div className="space-y-2">
        <div>
          <span className="font-medium">Symbol:</span> {data.symbol}
        </div>
        <div>
          <span className="font-medium">Market Type:</span> {data.marketType}
        </div>
        <div>
          <span className="font-medium">Timeframe:</span> {data.timeframe}
        </div>
        <div>
          <span className="font-medium">Candles:</span> {data.candles.length}
        </div>
      </div>

      <div className="space-y-2">
        <h4 className="font-medium">Order Blocks: {orderBlocks.length}</h4>
        {orderBlocks.length > 0 && (
          <div className="text-sm text-muted-foreground">
            {orderBlocks.filter((ob) => ob.type === "bullish").length} bullish,{" "}
            {orderBlocks.filter((ob) => ob.type === "bearish").length} bearish
          </div>
        )}
      </div>

      <div className="space-y-2">
        <h4 className="font-medium">Fair Value Gaps: {fvgs.length}</h4>
        {fvgs.length > 0 && (
          <div className="text-sm text-muted-foreground">
            {fvgs.filter((fvg) => fvg.type === "bullish").length} bullish,{" "}
            {fvgs.filter((fvg) => fvg.type === "bearish").length} bearish
          </div>
        )}
      </div>
    </div>
  );
}

