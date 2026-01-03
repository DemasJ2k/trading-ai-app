export interface ScalpingKnowledgeEntry {
  id: string;
  title: string;
  category: string;
  content: string;
  concepts: string[];
}

export const scalpingKnowledgeBase: ScalpingKnowledgeEntry[] = [
  {
    id: "scalp-001",
    title: "Scalping Fundamentals",
    category: "core_concept",
    content: `Scalping is a trading strategy focused on making many small profits from quick trades, typically holding positions for seconds to minutes.

Key Principles:
1. High frequency, low risk per trade
2. Focus on tight spreads and low commissions
3. Requires fast execution and decision-making
4. Best suited for liquid markets (major forex pairs, indices)
5. Risk management is critical - small losses add up quickly

Timeframes: Typically 1-minute to 5-minute charts, with 15-minute for context.`,
    concepts: ["scalping", "high frequency", "quick trades", "timeframes"],
  },
  {
    id: "scalp-002",
    title: "Entry Techniques",
    category: "strategy",
    content: `Effective scalping entry techniques:

1. Breakout Scalping:
   - Enter on break of consolidation zones
   - Use volume confirmation
   - Target: 5-10 pips/points

2. Pullback Scalping:
   - Enter on retracement to key levels
   - Use moving averages or trendlines
   - Target: continuation of trend

3. Range Scalping:
   - Buy at support, sell at resistance
   - Works in sideways markets
   - Quick in-and-out trades`,
    concepts: ["entries", "breakouts", "pullbacks", "ranges"],
  },
];

export function getScalpingKnowledgeByCategory(
  category: string
): ScalpingKnowledgeEntry[] {
  return scalpingKnowledgeBase.filter((entry) => entry.category === category);
}

export function searchScalpingKnowledge(query: string): ScalpingKnowledgeEntry[] {
  const lowerQuery = query.toLowerCase();
  return scalpingKnowledgeBase.filter(
    (entry) =>
      entry.title.toLowerCase().includes(lowerQuery) ||
      entry.content.toLowerCase().includes(lowerQuery) ||
      entry.concepts.some((concept) => concept.toLowerCase().includes(lowerQuery))
  );
}

