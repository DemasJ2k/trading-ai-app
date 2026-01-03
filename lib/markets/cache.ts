import { db } from "@/lib/db/client";
import { marketDataCache } from "@/lib/db/schema";
import { eq, lt } from "drizzle-orm";
import { MarketData, Timeframe, MarketType } from "./types";

const CACHE_DURATION_MS = 5 * 60 * 1000;

export async function getCachedMarketData(
  symbol: string,
  marketType: MarketType,
  timeframe: Timeframe
): Promise<MarketData | null> {
  const now = new Date();

  const allCached = await db
    .select()
    .from(marketDataCache)
    .where(eq(marketDataCache.symbol, symbol));
  
  const cached = allCached.filter(
    (c) => c.marketType === marketType && c.timeframe === timeframe
  );

  if (cached.length > 0 && cached[0].expiresAt > now) {
    return cached[0].data as unknown as MarketData;
  }

  return null;
}

export async function cacheMarketData(data: MarketData): Promise<void> {
  const expiresAt = new Date(Date.now() + CACHE_DURATION_MS);

  const allCached = await db
    .select()
    .from(marketDataCache)
    .where(eq(marketDataCache.symbol, data.symbol));
  
  const toDelete = allCached.filter(
    (c) => c.marketType === data.marketType && c.timeframe === data.timeframe
  );
  
  for (const entry of toDelete) {
    await db
      .delete(marketDataCache)
      .where(eq(marketDataCache.id, entry.id));
  }

  await db.insert(marketDataCache).values({
    symbol: data.symbol,
    marketType: data.marketType,
    timeframe: data.timeframe,
    data: data as unknown as Record<string, any>,
    expiresAt,
  });
}

export async function clearExpiredCache(): Promise<void> {
  const now = new Date();
  await db.delete(marketDataCache).where(lt(marketDataCache.expiresAt, now));
}

