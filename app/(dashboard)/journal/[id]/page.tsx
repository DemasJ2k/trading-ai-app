"use client";

import { useEffect, useState } from "react";
import { useParams, useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import Link from "next/link";

interface JournalEntry {
  id: string;
  title: string;
  content: string;
  type: string;
  createdAt: string;
  updatedAt: string;
}

export default function JournalEntryPage() {
  const params = useParams();
  const router = useRouter();
  const [entry, setEntry] = useState<JournalEntry | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetchEntry();
  }, [params.id]);

  const fetchEntry = async () => {
    try {
      const response = await fetch(`/api/journal/${params.id}`);
      const data = await response.json();
      setEntry(data.entry);
    } catch (error) {
      console.error("Error fetching entry:", error);
    } finally {
      setLoading(false);
    }
  };

  const handleDelete = async () => {
    if (!confirm("Are you sure you want to delete this entry?")) return;

    try {
      const response = await fetch(`/api/journal/${params.id}`, {
        method: "DELETE",
      });

      if (response.ok) {
        router.push("/journal");
      } else {
        alert("Failed to delete entry");
      }
    } catch (error) {
      console.error("Error deleting entry:", error);
      alert("Failed to delete entry");
    }
  };

  if (loading) {
    return <div>Loading...</div>;
  }

  if (!entry) {
    return (
      <div>
        <p>Entry not found</p>
        <Link href="/journal">Back to Journal</Link>
      </div>
    );
  }

  return (
    <div className="max-w-4xl mx-auto space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-3xl font-bold">{entry.title}</h1>
          <p className="text-muted-foreground mt-2">
            {entry.type === "ai_log" ? "AI Log" : "Document"} •{" "}
            {new Date(entry.updatedAt).toLocaleString()}
          </p>
        </div>
        <div className="flex gap-2">
          <Link href={`/journal/${entry.id}/edit`}>
            <Button variant="outline">Edit</Button>
          </Link>
          <Button variant="destructive" onClick={handleDelete}>
            Delete
          </Button>
        </div>
      </div>

      <div className="prose max-w-none bg-card p-6 rounded-lg border border-border">
        <div className="whitespace-pre-wrap">{entry.content}</div>
      </div>
    </div>
  );
}

