import { storeMemory, searchMemory, deleteMemory, MemoryEntry } from "@/lib/vector/memory";
import { db } from "@/lib/db/client";
import { memoryEmbeddings } from "@/lib/db/schema";
import { eq, and } from "drizzle-orm";

export interface StoredMemory {
  id: string;
  userId: string;
  entityType: "conversation" | "journal" | "strategy" | "tool" | "playbook";
  entityId: string;
  content: string;
  metadata?: Record<string, any>;
}

export async function storeMemoryEntry(
  userId: string,
  entry: StoredMemory
): Promise<void> {
  const collectionName = `user_${userId}_memory`;

  const memoryEntry: MemoryEntry = {
    id: entry.id,
    content: entry.content,
    metadata: {
      ...entry.metadata,
      userId,
      entityType: entry.entityType,
      entityId: entry.entityId,
    },
  };

  await storeMemory(collectionName, [memoryEntry]);

  await db.insert(memoryEmbeddings).values({
    id: entry.id,
    userId,
    entityType: entry.entityType,
    entityId: entry.entityId,
    vectorId: entry.id,
    content: entry.content,
    metadata: entry.metadata || {},
  });
}

export async function retrieveRelevantMemories(
  userId: string,
  query: string,
  limit: number = 5,
  entityTypes?: StoredMemory["entityType"][]
): Promise<StoredMemory[]> {
  const collectionName = `user_${userId}_memory`;

  const results = await searchMemory(collectionName, query, limit * 2);

  const filtered = entityTypes
    ? results.filter((r) => entityTypes.includes(r.metadata?.entityType))
    : results;

  return filtered.slice(0, limit).map((result) => ({
    id: result.id,
    userId: result.metadata?.userId || userId,
    entityType: result.metadata?.entityType || "conversation",
    entityId: result.metadata?.entityId || "",
    content: result.content,
    metadata: result.metadata,
  }));
}

export async function deleteMemoryEntry(
  userId: string,
  memoryId: string
): Promise<void> {
  const collectionName = `user_${userId}_memory`;

  await deleteMemory(collectionName, [memoryId]);

  await db.delete(memoryEmbeddings).where(eq(memoryEmbeddings.id, memoryId));
}

export async function deleteMemoriesByEntity(
  userId: string,
  entityType: StoredMemory["entityType"],
  entityId: string
): Promise<void> {
  const entries = await db
    .select()
    .from(memoryEmbeddings)
    .where(
      and(
        eq(memoryEmbeddings.userId, userId),
        eq(memoryEmbeddings.entityType, entityType),
        eq(memoryEmbeddings.entityId, entityId)
      )
    );

  if (entries.length > 0) {
    const collectionName = `user_${userId}_memory`;
    const ids = entries.map((e) => e.id);

    await deleteMemory(collectionName, ids);

    const allEntries = await db
      .select()
      .from(memoryEmbeddings)
      .where(eq(memoryEmbeddings.userId, userId));
    
    const entriesToDelete = allEntries.filter(
      (e) => e.entityType === entityType && e.entityId === entityId
    );
    
    if (entriesToDelete.length > 0) {
      const idsToDelete = entriesToDelete.map((e) => e.id);
      await db
        .delete(memoryEmbeddings)
        .where(eq(memoryEmbeddings.id, idsToDelete[0]));
      
      // Delete remaining if any
      for (let i = 1; i < idsToDelete.length; i++) {
        await db
          .delete(memoryEmbeddings)
          .where(eq(memoryEmbeddings.id, idsToDelete[i]));
      }
    }
  }
}

