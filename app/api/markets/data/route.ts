import { NextRequest, NextResponse } from "next/server";
import { getCurrentUser } from "@/lib/auth/session";
import { PolygonClient } from "@/lib/markets/polygon";
import { getCachedMarketData, cacheMarketData } from "@/lib/markets/cache";
import { MarketType, Timeframe } from "@/lib/markets/types";

export async function GET(request: NextRequest) {
  try {
    const user = await getCurrentUser();
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const searchParams = request.nextUrl.searchParams;
    const symbol = searchParams.get("symbol");
    const marketType = searchParams.get("marketType") as MarketType;
    const timeframe = searchParams.get("timeframe") as Timeframe;
    const from = searchParams.get("from");
    const to = searchParams.get("to");

    if (!symbol || !marketType || !timeframe || !from || !to) {
      return NextResponse.json(
        { error: "Missing required parameters" },
        { status: 400 }
      );
    }

    // Check cache first
    const cached = await getCachedMarketData(symbol, marketType, timeframe);
    if (cached) {
      return NextResponse.json({ data: cached });
    }

    // Fetch from Polygon
    const client = new PolygonClient();
    const fromDate = new Date(from);
    const toDate = new Date(to);

    const marketData = await client.getMarketData(
      symbol,
      marketType,
      timeframe,
      fromDate,
      toDate
    );

    // Cache the data
    await cacheMarketData(marketData);

    return NextResponse.json({ data: marketData });
  } catch (error) {
    console.error("Error fetching market data:", error);
    return NextResponse.json(
      { error: "Failed to fetch market data" },
      { status: 500 }
    );
  }
}

