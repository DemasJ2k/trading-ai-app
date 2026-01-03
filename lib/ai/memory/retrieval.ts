import { retrieveRelevantMemories, StoredMemory } from "./store";

export interface ContextMemory {
  conversations: StoredMemory[];
  journal: StoredMemory[];
  strategies: StoredMemory[];
  tools: StoredMemory[];
  playbooks: StoredMemory[];
}

export async function buildContextFromMemory(
  userId: string,
  query: string,
  options: {
    maxConversations?: number;
    maxJournal?: number;
    maxStrategies?: number;
    maxTools?: number;
    maxPlaybooks?: number;
  } = {}
): Promise<ContextMemory> {
  const {
    maxConversations = 3,
    maxJournal = 2,
    maxStrategies = 2,
    maxTools = 2,
    maxPlaybooks = 2,
  } = options;

  const [conversations, journal, strategies, tools, playbooks] = await Promise.all([
    retrieveRelevantMemories(userId, query, maxConversations, ["conversation"]),
    retrieveRelevantMemories(userId, query, maxJournal, ["journal"]),
    retrieveRelevantMemories(userId, query, maxStrategies, ["strategy"]),
    retrieveRelevantMemories(userId, query, maxTools, ["tool"]),
    retrieveRelevantMemories(userId, query, maxPlaybooks, ["playbook"]),
  ]);

  return {
    conversations,
    journal,
    strategies,
    tools,
    playbooks,
  };
}

export function formatContextForPrompt(context: ContextMemory): string {
  const sections: string[] = [];

  if (context.conversations.length > 0) {
    sections.push("## Relevant Previous Conversations");
    context.conversations.forEach((mem, idx) => {
      sections.push(`\n### Conversation ${idx + 1}`);
      sections.push(mem.content);
    });
  }

  if (context.journal.length > 0) {
    sections.push("\n## Relevant Journal Entries");
    context.journal.forEach((mem, idx) => {
      sections.push(`\n### Journal Entry ${idx + 1}`);
      sections.push(mem.content);
    });
  }

  if (context.strategies.length > 0) {
    sections.push("\n## Relevant Trading Strategies");
    context.strategies.forEach((mem, idx) => {
      sections.push(`\n### Strategy ${idx + 1}`);
      sections.push(mem.content);
    });
  }

  if (context.tools.length > 0) {
    sections.push("\n## Relevant Analysis Tools");
    context.tools.forEach((mem, idx) => {
      sections.push(`\n### Tool ${idx + 1}`);
      sections.push(mem.content);
    });
  }

  if (context.playbooks.length > 0) {
    sections.push("\n## Relevant Trading Playbooks");
    context.playbooks.forEach((mem, idx) => {
      sections.push(`\n### Playbook ${idx + 1}`);
      sections.push(mem.content);
    });
  }

  return sections.join("\n");
}

