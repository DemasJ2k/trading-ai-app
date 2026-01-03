import { ictKnowledgeBase, ICTKnowledgeEntry } from "./ict";
import { scalpingKnowledgeBase, ScalpingKnowledgeEntry } from "./scalping";

export type KnowledgeEntry = ICTKnowledgeEntry | ScalpingKnowledgeEntry;

export function getAllKnowledge(): KnowledgeEntry[] {
  return [...ictKnowledgeBase, ...scalpingKnowledgeBase];
}

export function getKnowledgeByCategory(category: string): KnowledgeEntry[] {
  return getAllKnowledge().filter((entry) => entry.category === category);
}

export function searchKnowledge(query: string): KnowledgeEntry[] {
  const lowerQuery = query.toLowerCase();
  return getAllKnowledge().filter(
    (entry) =>
      entry.title.toLowerCase().includes(lowerQuery) ||
      entry.content.toLowerCase().includes(lowerQuery) ||
      entry.concepts.some((concept) => concept.toLowerCase().includes(lowerQuery))
  );
}

export function formatKnowledgeForPrompt(entries: KnowledgeEntry[]): string {
  if (entries.length === 0) {
    return "";
  }

  const sections: string[] = ["# Trading Knowledge Base\n"];

  const ictEntries = entries.filter((e) => e.id.startsWith("ict-"));
  const scalpEntries = entries.filter((e) => e.id.startsWith("scalp-"));

  if (ictEntries.length > 0) {
    sections.push("## ICT (Inner Circle Trader) Knowledge\n");
    ictEntries.forEach((entry) => {
      sections.push(`### ${entry.title}`);
      sections.push(`Category: ${entry.category}`);
      sections.push(entry.content);
      sections.push("");
    });
  }

  if (scalpEntries.length > 0) {
    sections.push("## Scalping Knowledge\n");
    scalpEntries.forEach((entry) => {
      sections.push(`### ${entry.title}`);
      sections.push(`Category: ${entry.category}`);
      sections.push(entry.content);
      sections.push("");
    });
  }

  return sections.join("\n");
}

export function getRelevantKnowledge(query: string, limit: number = 5): string {
  const results = searchKnowledge(query);
  const topResults = results.slice(0, limit);
  return formatKnowledgeForPrompt(topResults);
}

