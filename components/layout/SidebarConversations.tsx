"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { cn } from "@/lib/utils/cn";
import { MessageSquare } from "lucide-react";

interface Conversation {
  id: string;
  title: string;
  updatedAt: string;
}

export default function SidebarConversations() {
  const [conversations, setConversations] = useState<Conversation[]>([]);
  const pathname = usePathname();

  useEffect(() => {
    fetch("/api/conversations")
      .then((res) => res.json())
      .then((data) => setConversations(data.conversations || []))
      .catch(() => setConversations([]));
  }, []);

  return (
    <div className="space-y-1">
      {conversations.length === 0 ? (
        <p className="px-3 py-2 text-sm text-muted-foreground">No conversations</p>
      ) : (
        conversations.map((conv) => {
          const isActive = pathname === `/conversations/${conv.id}`;
          return (
            <Link
              key={conv.id}
              href={`/conversations/${conv.id}`}
              className={cn(
                "flex items-center gap-2 px-3 py-2 rounded-md text-sm transition-colors",
                isActive
                  ? "bg-primary text-primary-foreground"
                  : "hover:bg-accent text-foreground"
              )}
            >
              <MessageSquare size={16} />
              <span className="truncate">{conv.title || "New Conversation"}</span>
            </Link>
          );
        })
      )}
      <Link
        href="/conversations/new"
        className="flex items-center gap-2 px-3 py-2 rounded-md text-sm text-primary hover:bg-accent"
      >
        <MessageSquare size={16} />
        <span>New Conversation</span>
      </Link>
    </div>
  );
}

