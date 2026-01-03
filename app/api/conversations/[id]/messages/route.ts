import { NextRequest, NextResponse } from "next/server";
import { getCurrentUser } from "@/lib/auth/session";
import { db } from "@/lib/db/client";
import { conversations, messages } from "@/lib/db/schema";
import { eq, and } from "drizzle-orm";
import { AIProviderRouter, UnifiedMessage } from "@/lib/ai/providers/router";
import { buildConversationContext } from "@/lib/ai/memory/context";
import { buildSystemPrompt } from "@/lib/ai/prompts/system";
import { storeMemoryEntry } from "@/lib/ai/memory/store";
import { randomUUID } from "crypto";

export async function POST(
  request: NextRequest,
  { params }: { params: { id: string } }
) {
  try {
    const user = await getCurrentUser();
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const body = await request.json();
    const { content } = body;

    if (!content) {
      return NextResponse.json(
        { error: "Message content is required" },
        { status: 400 }
      );
    }

    // Verify conversation belongs to user
    const allConversations = await db
      .select()
      .from(conversations)
      .where(eq(conversations.id, params.id));
    
    const conversation = allConversations.filter((c) => c.userId === user.id);

    if (conversation.length === 0) {
      return NextResponse.json(
        { error: "Conversation not found" },
        { status: 404 }
      );
    }

    // Store user message
    const [userMessage] = await db
      .insert(messages)
      .values({
        conversationId: params.id,
        role: "user",
        content,
      })
      .returning();

    // Get conversation history
    const history = await db
      .select()
      .from(messages)
      .where(eq(messages.conversationId, params.id))
      .orderBy(messages.createdAt);

    // Build messages for AI
    const aiMessages: UnifiedMessage[] = history.map((msg) => ({
      role: msg.role as "user" | "assistant",
      content: msg.content,
    }));

    // Build context with memory and knowledge base
    const userId = user.id || "";
    const context = await buildConversationContext(
      userId,
      aiMessages,
      buildSystemPrompt(content, true),
      buildSystemPrompt(content, true)
    );

    // Initialize AI provider router
    const router = new AIProviderRouter(
      process.env.ANTHROPIC_API_KEY,
      process.env.OPENAI_API_KEY,
      (conversation[0].aiProvider as "anthropic" | "openai") || "anthropic"
    );

    // Get AI response
    const aiResponse = await router.chat(
      context.messages,
      conversation[0].aiProvider as "anthropic" | "openai",
      context.systemPrompt
    );

    // Store AI message
    const [assistantMessage] = await db
      .insert(messages)
      .values({
        conversationId: params.id,
        role: "assistant",
        content: aiResponse.content,
        metadata: {
          provider: aiResponse.provider,
          usage: aiResponse.usage,
        },
      })
      .returning();

    // Store conversation in memory
    const conversationText = `${content}\n\n${aiResponse.content}`;
    await storeMemoryEntry(userId, {
      id: randomUUID(),
      userId: userId,
      entityType: "conversation",
      entityId: params.id,
      content: conversationText,
      metadata: {
        title: conversation[0].title,
        timestamp: new Date().toISOString(),
      },
    });

    // Update conversation timestamp
    await db
      .update(conversations)
      .set({ updatedAt: new Date() })
      .where(eq(conversations.id, params.id));

    return NextResponse.json({
      userMessage,
      assistantMessage,
    });
  } catch (error) {
    console.error("Error sending message:", error);
    return NextResponse.json(
      { error: "Internal server error" },
      { status: 500 }
    );
  }
}

