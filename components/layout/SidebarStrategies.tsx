"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { cn } from "@/lib/utils/cn";
import { BookMarked } from "lucide-react";

interface Strategy {
  id: string;
  name: string;
  category?: string;
  updatedAt: string;
}

export default function SidebarStrategies() {
  const [strategies, setStrategies] = useState<Strategy[]>([]);
  const pathname = usePathname();

  useEffect(() => {
    // Fetch strategies
    fetch("/api/strategies")
      .then((res) => res.json())
      .then((data) => setStrategies(data.strategies || []))
      .catch(() => setStrategies([]));
  }, []);

  return (
    <div className="space-y-1">
      {strategies.length === 0 ? (
        <p className="px-3 py-2 text-sm text-muted-foreground">No strategies</p>
      ) : (
        strategies.slice(0, 5).map((strategy) => {
          const isActive = pathname === `/strategies/${strategy.id}`;
          return (
            <Link
              key={strategy.id}
              href={`/strategies/${strategy.id}`}
              className={cn(
                "flex items-center gap-2 px-3 py-2 rounded-md text-sm transition-colors",
                isActive
                  ? "bg-primary text-primary-foreground"
                  : "hover:bg-accent text-foreground"
              )}
            >
              <BookMarked size={16} />
              <span className="truncate">{strategy.name}</span>
            </Link>
          );
        })
      )}
      <Link
        href="/strategies/new"
        className="flex items-center gap-2 px-3 py-2 rounded-md text-sm text-primary hover:bg-accent"
      >
        <BookMarked size={16} />
        <span>New Strategy</span>
      </Link>
    </div>
  );
}

