import type { ChromaClient } from "chromadb";
import type { Pinecone } from "@pinecone-database/pinecone";

// Server-side only imports
let ChromaClientClass: typeof ChromaClient | null = null;
let PineconeClass: typeof Pinecone | null = null;

export type VectorDBType = "chroma" | "pinecone";

let chromaClient: ChromaClient | null = null;
let pineconeClient: Pinecone | null = null;

export async function getChromaClient(): Promise<ChromaClient> {
  if (!ChromaClientClass) {
    const chromadb = await import("chromadb");
    ChromaClientClass = chromadb.ChromaClient;
  }
  if (!chromaClient && ChromaClientClass) {
    const path = process.env.CHROMA_DB_PATH || "./chroma_db";
    chromaClient = new ChromaClientClass({
      path,
    });
  }
  return chromaClient as ChromaClient;
}

export async function getPineconeClient(): Promise<Pinecone> {
  if (!PineconeClass) {
    const pinecone = await import("@pinecone-database/pinecone");
    PineconeClass = pinecone.Pinecone;
  }
  if (!pineconeClient && PineconeClass) {
    if (!process.env.PINECONE_API_KEY) {
      throw new Error("PINECONE_API_KEY environment variable is not set");
    }
    pineconeClient = new PineconeClass({
      apiKey: process.env.PINECONE_API_KEY,
    });
  }
  return pineconeClient as Pinecone;
}

export function getVectorDBType(): VectorDBType {
  if (process.env.PINECONE_API_KEY) {
    return "pinecone";
  }
  return "chroma";
}

export async function getOrCreateCollection(name: string) {
  const dbType = getVectorDBType();

  if (dbType === "pinecone") {
    const client = await getPineconeClient();
    const indexName = process.env.PINECONE_INDEX_NAME || "trading-ai-memory";
    const index = client.index(indexName);
    return index;
  } else {
    const client = await getChromaClient();
    try {
      const collection = await client.getOrCreateCollection({
        name,
        embeddingFunction: undefined,
      });
      return collection;
    } catch {
      const collection = await client.getOrCreateCollection({
        name,
        embeddingFunction: undefined,
      });
      return collection;
    }
  }
}

