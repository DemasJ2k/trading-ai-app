"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { Button } from "@/components/ui/button";
import { Plus, BookMarked } from "lucide-react";

interface Strategy {
  id: string;
  name: string;
  description: string | null;
  category: string | null;
  updatedAt: string;
}

export default function StrategiesPage() {
  const [strategies, setStrategies] = useState<Strategy[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetchStrategies();
  }, []);

  const fetchStrategies = async () => {
    try {
      const response = await fetch("/api/strategies");
      const data = await response.json();
      setStrategies(data.strategies || []);
    } catch (error) {
      console.error("Error fetching strategies:", error);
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
          <h1 className="text-3xl font-bold">Strategies</h1>
          <p className="text-muted-foreground mt-2">
            Trading strategies, tools, and playbooks
          </p>
        </div>
        <Link href="/strategies/new">
          <Button>
            <Plus size={16} className="mr-2" />
            New Strategy
          </Button>
        </Link>
      </div>

      {strategies.length === 0 ? (
        <div className="text-center py-12 text-muted-foreground">
          <BookMarked size={48} className="mx-auto mb-4 opacity-50" />
          <p>No strategies yet</p>
          <Link href="/strategies/new" className="text-primary hover:underline">
            Create your first strategy
          </Link>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          {strategies.map((strategy) => (
            <Link
              key={strategy.id}
              href={`/strategies/${strategy.id}`}
              className="p-6 bg-card rounded-lg border border-border hover:border-primary transition-colors"
            >
              <h3 className="font-semibold text-lg mb-2">{strategy.name}</h3>
              {strategy.description && (
                <p className="text-sm text-muted-foreground mb-4 line-clamp-3">
                  {strategy.description}
                </p>
              )}
              <div className="flex items-center justify-between text-xs text-muted-foreground">
                {strategy.category && (
                  <span className="px-2 py-1 bg-muted rounded">
                    {strategy.category}
                  </span>
                )}
                <span>
                  {new Date(strategy.updatedAt).toLocaleDateString()}
                </span>
              </div>
            </Link>
          ))}
        </div>
      )}
    </div>
  );
}

