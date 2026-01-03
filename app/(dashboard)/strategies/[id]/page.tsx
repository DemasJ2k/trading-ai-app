"use client";

import { useEffect, useState } from "react";
import { useParams, useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import Link from "next/link";

interface Strategy {
  id: string;
  name: string;
  description: string | null;
  content: string;
  category: string | null;
  updatedAt: string;
}

export default function StrategyPage() {
  const params = useParams();
  const router = useRouter();
  const [strategy, setStrategy] = useState<Strategy | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetchStrategy();
  }, [params.id]);

  const fetchStrategy = async () => {
    try {
      const response = await fetch(`/api/strategies/${params.id}`);
      const data = await response.json();
      setStrategy(data.strategy);
    } catch (error) {
      console.error("Error fetching strategy:", error);
    } finally {
      setLoading(false);
    }
  };

  const handleDelete = async () => {
    if (!confirm("Are you sure you want to delete this strategy?")) return;

    try {
      const response = await fetch(`/api/strategies/${params.id}`, {
        method: "DELETE",
      });

      if (response.ok) {
        router.push("/strategies");
      } else {
        alert("Failed to delete strategy");
      }
    } catch (error) {
      console.error("Error deleting strategy:", error);
      alert("Failed to delete strategy");
    }
  };

  if (loading) {
    return <div>Loading...</div>;
  }

  if (!strategy) {
    return (
      <div>
        <p>Strategy not found</p>
        <Link href="/strategies">Back to Strategies</Link>
      </div>
    );
  }

  return (
    <div className="max-w-4xl mx-auto space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-3xl font-bold">{strategy.name}</h1>
          {strategy.description && (
            <p className="text-muted-foreground mt-2">{strategy.description}</p>
          )}
          <p className="text-muted-foreground mt-2">
            {strategy.category && (
              <span className="px-2 py-1 bg-muted rounded mr-2">
                {strategy.category}
              </span>
            )}
            Updated {new Date(strategy.updatedAt).toLocaleString()}
          </p>
        </div>
        <div className="flex gap-2">
          <Link href={`/strategies/${strategy.id}/edit`}>
            <Button variant="outline">Edit</Button>
          </Link>
          <Button variant="destructive" onClick={handleDelete}>
            Delete
          </Button>
        </div>
      </div>

      <div className="prose max-w-none bg-card p-6 rounded-lg border border-border">
        <div className="whitespace-pre-wrap">{strategy.content}</div>
      </div>
    </div>
  );
}

