import { buildContextFromMemory, formatContextForPrompt } from "./retrieval";
import { UnifiedMessage } from "../providers/router";

export interface ConversationContext {
  messages: UnifiedMessage[];
  relevantMemories: string;
  systemPrompt: string;
}

export async function buildConversationContext(
  userId: string,
  currentMessages: UnifiedMessage[],
  baseSystemPrompt: string,
  knowledgeBaseContext?: string
): Promise<ConversationContext> {
  const lastUserMessage =
    currentMessages
      .slice()
      .reverse()
      .find((m) => m.role === "user")?.content || "";

  const context = await buildContextFromMemory(userId, lastUserMessage, {
    maxConversations: 3,
    maxJournal: 2,
    maxStrategies: 2,
    maxTools: 1,
    maxPlaybooks: 1,
  });

  const relevantMemories = formatContextForPrompt(context);

  let systemPrompt = baseSystemPrompt;

  if (knowledgeBaseContext) {
    systemPrompt += `\n\n## Knowledge Base Context\n${knowledgeBaseContext}`;
  }

  if (relevantMemories) {
    systemPrompt += `\n\n## Relevant User Context\n${relevantMemories}`;
  }

  return {
    messages: currentMessages,
    relevantMemories,
    systemPrompt,
  };
}

