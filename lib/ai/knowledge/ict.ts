export interface ICTKnowledgeEntry {
  id: string;
  title: string;
  category: string;
  content: string;
  concepts: string[];
}

export const ictKnowledgeBase: ICTKnowledgeEntry[] = [
  {
    id: "ict-001",
    title: "Smart Money Concept",
    category: "core_concept",
    content: `The Smart Money Concept (SMC) is the foundation of ICT trading methodology. It posits that large financial institutions (smart money) move markets, and retail traders should align with these movements rather than trade against them. Key principles include:

1. Smart money accumulates positions at key levels before making large moves
2. Retail traders often enter at the wrong time, creating liquidity for smart money
3. Price action reveals smart money intent through specific patterns
4. Market structure breaks indicate smart money accumulation or distribution phases`,
    concepts: ["smart money", "institutional trading", "market structure", "liquidity"],
  },
  {
    id: "ict-002",
    title: "Order Blocks",
    category: "pattern",
    content: `Order Blocks are areas where smart money placed large orders, creating significant price movements. They appear as the last bullish or bearish candle before a strong move in the opposite direction.

Characteristics:
- Bullish Order Block: Last bearish candle before a strong bullish move
- Bearish Order Block: Last bullish candle before a strong bearish move
- These zones act as support/resistance and are prime entry areas
- Order blocks are invalidated if price breaks through them with momentum`,
    concepts: ["order blocks", "support", "resistance", "entry zones"],
  },
  {
    id: "ict-003",
    title: "Fair Value Gaps (FVG)",
    category: "pattern",
    content: `Fair Value Gaps are three-candle patterns where the middle candle's range doesn't overlap with the previous and next candles, creating an imbalance in price.

Trading FVGs:
- Bullish FVG: Gap between low of first candle and high of third candle
- Bearish FVG: Gap between high of first candle and low of third candle
- Price tends to return to fill these gaps
- FVGs can act as support/resistance levels
- Best traded on higher timeframes (4H, Daily)`,
    concepts: ["fair value gaps", "imbalance", "price gaps", "mean reversion"],
  },
];

export function getICTKnowledgeByCategory(category: string): ICTKnowledgeEntry[] {
  return ictKnowledgeBase.filter((entry) => entry.category === category);
}

export function searchICTKnowledge(query: string): ICTKnowledgeEntry[] {
  const lowerQuery = query.toLowerCase();
  return ictKnowledgeBase.filter(
    (entry) =>
      entry.title.toLowerCase().includes(lowerQuery) ||
      entry.content.toLowerCase().includes(lowerQuery) ||
      entry.concepts.some((concept) => concept.toLowerCase().includes(lowerQuery))
  );
}

