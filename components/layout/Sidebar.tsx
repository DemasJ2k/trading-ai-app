"use client";

import { useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { cn } from "@/lib/utils/cn";
import {
  MessageSquare,
  BookOpen,
  BookMarked,
  Settings,
  User,
  ChevronLeft,
  ChevronRight,
} from "lucide-react";
import SidebarConversations from "./SidebarConversations";
import SidebarJournal from "./SidebarJournal";
import SidebarStrategies from "./SidebarStrategies";

export default function Sidebar() {
  const [isOpen, setIsOpen] = useState(true);
  const pathname = usePathname();

  const navItems = [
    { href: "/dashboard", label: "Dashboard", icon: MessageSquare },
    { href: "/markets", label: "Markets", icon: MessageSquare },
  ];

  const sidebarSections = [
    {
      id: "conversations",
      label: "Conversations",
      icon: MessageSquare,
      component: SidebarConversations,
    },
    {
      id: "journal",
      label: "Journal",
      icon: BookOpen,
      component: SidebarJournal,
    },
    {
      id: "strategies",
      label: "Strategies",
      icon: BookMarked,
      component: SidebarStrategies,
    },
  ];

  const bottomItems = [
    { href: "/settings", label: "Settings", icon: Settings },
    { href: "/account", label: "Account", icon: User },
  ];

  return (
    <aside
      className={cn(
        "fixed left-0 top-0 h-full bg-card border-r border-border transition-all duration-300 z-40",
        isOpen ? "w-64" : "w-16"
      )}
    >
      <div className="flex flex-col h-full">
        <div className="flex items-center justify-between p-4 border-b border-border">
          {isOpen && <h2 className="font-semibold text-lg">Trading AI</h2>}
          <button
            onClick={() => setIsOpen(!isOpen)}
            className="p-2 hover:bg-accent rounded-md"
            aria-label="Toggle sidebar"
          >
            {isOpen ? <ChevronLeft size={20} /> : <ChevronRight size={20} />}
          </button>
        </div>

        <nav className="flex-1 overflow-y-auto p-4 space-y-2">
          {navItems.map((item) => {
            const Icon = item.icon;
            const isActive = pathname === item.href;
            return (
              <Link
                key={item.href}
                href={item.href}
                className={cn(
                  "flex items-center gap-3 px-3 py-2 rounded-md transition-colors",
                  isActive
                    ? "bg-primary text-primary-foreground"
                    : "hover:bg-accent text-foreground"
                )}
              >
                <Icon size={20} />
                {isOpen && <span>{item.label}</span>}
              </Link>
            );
          })}

          <div className="mt-6 space-y-4">
            {sidebarSections.map((section) => {
              const Icon = section.icon;
              const Component = section.component;
              return (
                <div key={section.id} className="space-y-2">
                  <div className="flex items-center gap-2 px-3 py-2 text-sm font-semibold text-muted-foreground">
                    <Icon size={16} />
                    {isOpen && <span>{section.label}</span>}
                  </div>
                  {isOpen && <Component />}
                </div>
              );
            })}
          </div>
        </nav>

        <div className="border-t border-border p-4 space-y-2">
          {bottomItems.map((item) => {
            const Icon = item.icon;
            const isActive = pathname === item.href;
            return (
              <Link
                key={item.href}
                href={item.href}
                className={cn(
                  "flex items-center gap-3 px-3 py-2 rounded-md transition-colors",
                  isActive
                    ? "bg-primary text-primary-foreground"
                    : "hover:bg-accent text-foreground"
                )}
              >
                <Icon size={20} />
                {isOpen && <span>{item.label}</span>}
              </Link>
            );
          })}
        </div>
      </div>
    </aside>
  );
}

