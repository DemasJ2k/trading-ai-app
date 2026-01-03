import { getOrCreateCollection, getVectorDBType } from "./client";
import type OpenAI from "openai";

let embeddingClient: OpenAI | null = null;

async function getEmbeddingClient(): Promise<OpenAI> {
  if (!embeddingClient) {
    if (!process.env.OPENAI_API_KEY) {
      throw new Error("OPENAI_API_KEY is required for embeddings");
    }
    const { default: OpenAI } = await import("openai");
    embeddingClient = new OpenAI({
      apiKey: process.env.OPENAI_API_KEY,
    });
  }
  return embeddingClient;
}

export async function generateEmbedding(text: string): Promise<number[]> {
  const client = await getEmbeddingClient();
  const response = await client.embeddings.create({
    model: "text-embedding-3-small",
    input: text,
  });
  return response.data[0].embedding;
}

export interface MemoryEntry {
  id: string;
  content: string;
  metadata?: Record<string, any>;
}

export async function storeMemory(
  collectionName: string,
  entries: MemoryEntry[]
): Promise<void> {
  const collection = await getOrCreateCollection(collectionName);
  const dbType = getVectorDBType();

  const embeddings = await Promise.all(
    entries.map((entry) => generateEmbedding(entry.content))
  );

  if (dbType === "pinecone") {
    const vectors = entries.map((entry, idx) => ({
      id: entry.id,
      values: embeddings[idx],
      metadata: {
        content: entry.content,
        ...entry.metadata,
      },
    }));
    await (collection as any).upsert(vectors);
  } else {
    await (collection as any).add({
      ids: entries.map((e) => e.id),
      embeddings: embeddings,
      documents: entries.map((e) => e.content),
      metadatas: entries.map((e) => e.metadata || {}),
    });
  }
}

export async function searchMemory(
  collectionName: string,
  query: string,
  limit: number = 5
): Promise<MemoryEntry[]> {
  const collection = await getOrCreateCollection(collectionName);
  const dbType = getVectorDBType();
  const queryEmbedding = await generateEmbedding(query);

  if (dbType === "pinecone") {
    const results = await (collection as any).query({
      vector: queryEmbedding,
      topK: limit,
      includeMetadata: true,
    });

    return (
      results.matches?.map((match: any) => ({
        id: match.id || "",
        content: (match.metadata?.content as string) || "",
        metadata: match.metadata as Record<string, any>,
      })) || []
    );
  } else {
    const results = await (collection as any).query({
      queryEmbeddings: [queryEmbedding],
      nResults: limit,
    });

    if (!results.documents || results.documents.length === 0) {
      return [];
    }

    const documents = results.documents[0] || [];
    const metadatas = results.metadatas?.[0] || [];
    const ids = results.ids?.[0] || [];

    return documents.map((doc: any, idx: number) => ({
      id: ids[idx] || "",
      content: doc || "",
      metadata: metadatas[idx] || {},
    }));
  }
}

export async function deleteMemory(
  collectionName: string,
  ids: string[]
): Promise<void> {
  const collection = await getOrCreateCollection(collectionName);
  const dbType = getVectorDBType();

  if (dbType === "pinecone") {
    await (collection as any).deleteMany(ids);
  } else {
    await (collection as any).delete({ ids });
  }
}

