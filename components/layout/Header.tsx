"use client";

import { signOut } from "next-auth/react";
import { Button } from "@/components/ui/button";
import { User } from "lucide-react";

export default function Header() {
  return (
    <header className="h-16 border-b border-border bg-card flex items-center justify-between px-6">
      <div className="flex items-center gap-4">
        <h1 className="text-xl font-semibold">Trading AI Analysis</h1>
      </div>
      <div className="flex items-center gap-4">
        <Button variant="ghost" size="sm" onClick={() => signOut()}>
          <User size={16} className="mr-2" />
          Sign Out
        </Button>
      </div>
    </header>
  );
}

