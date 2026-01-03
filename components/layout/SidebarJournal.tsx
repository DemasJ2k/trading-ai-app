"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { cn } from "@/lib/utils/cn";
import { BookOpen } from "lucide-react";

interface JournalEntry {
  id: string;
  title: string;
  updatedAt: string;
}

export default function SidebarJournal() {
  const [entries, setEntries] = useState<JournalEntry[]>([]);
  const pathname = usePathname();

  useEffect(() => {
    fetch("/api/journal")
      .then((res) => res.json())
      .then((data) => setEntries(data.entries || []))
      .catch(() => setEntries([]));
  }, []);

  return (
    <div className="space-y-1">
      {entries.length === 0 ? (
        <p className="px-3 py-2 text-sm text-muted-foreground">No entries</p>
      ) : (
        entries.slice(0, 5).map((entry) => {
          const isActive = pathname === `/journal/${entry.id}`;
          return (
            <Link
              key={entry.id}
              href={`/journal/${entry.id}`}
              className={cn(
                "flex items-center gap-2 px-3 py-2 rounded-md text-sm transition-colors",
                isActive
                  ? "bg-primary text-primary-foreground"
                  : "hover:bg-accent text-foreground"
              )}
            >
              <BookOpen size={16} />
              <span className="truncate">{entry.title}</span>
            </Link>
          );
        })
      )}
      <Link
        href="/journal/new"
        className="flex items-center gap-2 px-3 py-2 rounded-md text-sm text-primary hover:bg-accent"
      >
        <BookOpen size={16} />
        <span>New Entry</span>
      </Link>
    </div>
  );
}

