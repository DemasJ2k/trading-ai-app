"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { Button } from "@/components/ui/button";
import { Plus, BookOpen } from "lucide-react";

interface JournalEntry {
  id: string;
  title: string;
  content: string;
  type: string;
  createdAt: string;
  updatedAt: string;
}

export default function JournalPage() {
  const [entries, setEntries] = useState<JournalEntry[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetchEntries();
  }, []);

  const fetchEntries = async () => {
    try {
      const response = await fetch("/api/journal");
      const data = await response.json();
      setEntries(data.entries || []);
    } catch (error) {
      console.error("Error fetching entries:", error);
    } finally {
      setLoading(false);
    }
  };

  if (loading) {
    return <div>Loading...</div>;
  }

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-3xl font-bold">Journal</h1>
          <p className="text-muted-foreground mt-2">
            AI logs and your documents
          </p>
        </div>
        <Link href="/journal/new">
          <Button>
            <Plus size={16} className="mr-2" />
            New Entry
          </Button>
        </Link>
      </div>

      {entries.length === 0 ? (
        <div className="text-center py-12 text-muted-foreground">
          <BookOpen size={48} className="mx-auto mb-4 opacity-50" />
          <p>No journal entries yet</p>
          <Link href="/journal/new" className="text-primary hover:underline">
            Create your first entry
          </Link>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          {entries.map((entry) => (
            <Link
              key={entry.id}
              href={`/journal/${entry.id}`}
              className="p-6 bg-card rounded-lg border border-border hover:border-primary transition-colors"
            >
              <h3 className="font-semibold text-lg mb-2">{entry.title}</h3>
              <p className="text-sm text-muted-foreground mb-4 line-clamp-3">
                {entry.content}
              </p>
              <div className="flex items-center justify-between text-xs text-muted-foreground">
                <span>{entry.type === "ai_log" ? "AI Log" : "Document"}</span>
                <span>
                  {new Date(entry.updatedAt).toLocaleDateString()}
                </span>
              </div>
            </Link>
          ))}
        </div>
      )}
    </div>
  );
}

