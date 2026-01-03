import { describe, it, expect } from "vitest";
import {
  getAllKnowledge,
  searchKnowledge,
  getRelevantKnowledge,
} from "@/lib/ai/knowledge/loader";

describe("Knowledge Base", () => {
  it("should load all knowledge entries", () => {
    const knowledge = getAllKnowledge();
    expect(knowledge.length).toBeGreaterThan(0);
  });

  it("should search knowledge by query", () => {
    const results = searchKnowledge("order block");
    expect(results.length).toBeGreaterThan(0);
    expect(results.some((r) => r.title.toLowerCase().includes("order"))).toBe(true);
  });

  it("should get relevant knowledge for prompt", () => {
    const knowledge = getRelevantKnowledge("scalping strategy", 3);
    expect(knowledge.length).toBeGreaterThan(0);
    expect(knowledge).toContain("Scalping");
  });
});

