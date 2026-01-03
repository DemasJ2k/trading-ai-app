import { describe, it, expect } from "vitest";
import {
  detectOrderBlocks,
  detectFairValueGaps,
  calculateSMA,
} from "@/lib/markets/transformers";
import { Candlestick } from "@/lib/markets/types";

describe("Market Transformers", () => {
  describe("detectOrderBlocks", () => {
    it("should detect bullish order blocks", () => {
      const candles: Candlestick[] = [
        { timestamp: 1000, open: 100, high: 105, low: 95, close: 98, volume: 1000 },
        { timestamp: 2000, open: 98, high: 99, low: 97, close: 97, volume: 1000 }, // Bearish before move
        { timestamp: 3000, open: 97, high: 110, low: 96, close: 108, volume: 1000 }, // Strong bullish move
      ];

      const orderBlocks = detectOrderBlocks(candles);
      expect(orderBlocks.length).toBeGreaterThan(0);
      expect(orderBlocks[0].type).toBe("bullish");
    });

    it("should detect bearish order blocks", () => {
      const candles: Candlestick[] = [
        { timestamp: 1000, open: 100, high: 105, low: 95, close: 102, volume: 1000 },
        { timestamp: 2000, open: 102, high: 103, low: 101, close: 103, volume: 1000 }, // Bullish before move
        { timestamp: 3000, open: 103, high: 104, low: 90, close: 92, volume: 1000 }, // Strong bearish move
      ];

      const orderBlocks = detectOrderBlocks(candles);
      expect(orderBlocks.length).toBeGreaterThan(0);
      expect(orderBlocks[0].type).toBe("bearish");
    });
  });

  describe("detectFairValueGaps", () => {
    it("should detect bullish FVGs", () => {
      const candles: Candlestick[] = [
        { timestamp: 1000, open: 100, high: 105, low: 95, close: 98, volume: 1000 },
        { timestamp: 2000, open: 98, high: 99, low: 97, close: 99, volume: 1000 },
        { timestamp: 3000, open: 99, high: 110, low: 96, close: 108, volume: 1000 }, // Gap up
      ];

      const fvgs = detectFairValueGaps(candles);
      expect(fvgs.length).toBeGreaterThan(0);
    });
  });
});

