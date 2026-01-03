# Knowledge Base Contribution Guide

## Overview

The knowledge base contains pre-built trading knowledge for ICT (Inner Circle Trader) and Scalping strategies. The AI uses this knowledge to provide informed trading analysis.

## Structure

Knowledge entries are stored in:
- `lib/ai/knowledge/ict.ts` - ICT knowledge
- `lib/ai/knowledge/scalping.ts` - Scalping knowledge

## Entry Format

Each knowledge entry follows this structure:

```typescript
{
  id: string;           // Unique identifier (e.g., "ict-001")
  title: string;         // Entry title
  category: string;     // Category (e.g., "core_concept", "pattern", "strategy")
  content: string;      // Detailed content/explanation
  concepts: string[];   // Array of related concepts for search
}
```

## Adding New Entries

### ICT Knowledge

1. Open `lib/ai/knowledge/ict.ts`
2. Add your entry to the `ictKnowledgeBase` array:

```typescript
{
  id: "ict-009",
  title: "Your Title",
  category: "pattern", // or "core_concept", "timing", etc.
  content: `Your detailed explanation here...`,
  concepts: ["concept1", "concept2"],
}
```

### Scalping Knowledge

1. Open `lib/ai/knowledge/scalping.ts`
2. Add your entry to the `scalpingKnowledgeBase` array with similar format

## Categories

### ICT Categories
- `core_concept` - Fundamental concepts
- `pattern` - Trading patterns (Order Blocks, FVGs, etc.)
- `concept` - General concepts
- `timing` - Time-based strategies (Killzones)

### Scalping Categories
- `core_concept` - Fundamental scalping concepts
- `strategy` - Trading strategies
- `risk_management` - Risk management techniques
- `market_analysis` - Market analysis methods
- `indicators` - Technical indicators
- `psychology` - Trading psychology
- `mistakes` - Common mistakes to avoid

## Best Practices

1. **Be Specific**: Provide clear, actionable information
2. **Use Examples**: Include practical examples when possible
3. **Link Concepts**: Add related concepts to the `concepts` array for better searchability
4. **Format Clearly**: Use markdown-style formatting in content (headers, lists, etc.)
5. **Stay Accurate**: Ensure all information is accurate and up-to-date

## Testing

After adding entries, test the knowledge base:

```typescript
import { searchKnowledge } from "@/lib/ai/knowledge/loader";

const results = searchKnowledge("your search term");
console.log(results);
```

## Integration

The knowledge base is automatically integrated into AI prompts. When a user asks a question, relevant knowledge entries are retrieved and included in the system prompt.

## Contributing

1. Create a new knowledge entry following the format above
2. Test that it's searchable and retrievable
3. Ensure the content is accurate and helpful
4. Submit your contribution

