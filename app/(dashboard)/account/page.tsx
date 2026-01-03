"use client";

import { useEffect, useState } from "react";
import { useSession } from "next-auth/react";
import { Button } from "@/components/ui/button";

interface User {
  id: string;
  email: string;
  name: string | null;
  createdAt: string;
}

export default function AccountPage() {
  const { data: session } = useSession();
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(true);
  const [name, setName] = useState("");
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (session?.user) {
      setName(session.user.name || "");
      // In a real app, you'd fetch full user details from an API
      setUser({
        id: session.user.id || "",
        email: session.user.email || "",
        name: session.user.name || null,
        createdAt: new Date().toISOString(),
      });
      setLoading(false);
    }
  }, [session]);

  const handleSave = async () => {
    setSaving(true);
    try {
      // In a real app, you'd have an API endpoint to update user profile
      alert("Profile update functionality to be implemented");
    } catch (error) {
      console.error("Error updating profile:", error);
      alert("Failed to update profile");
    } finally {
      setSaving(false);
    }
  };

  if (loading) {
    return <div>Loading...</div>;
  }

  if (!user) {
    return <div>User not found</div>;
  }

  return (
    <div className="max-w-4xl mx-auto space-y-6">
      <div>
        <h1 className="text-3xl font-bold">Account</h1>
        <p className="text-muted-foreground mt-2">
          Manage your account and profile
        </p>
      </div>

      <div className="p-6 bg-card rounded-lg border border-border space-y-4">
        <h2 className="text-xl font-semibold">Profile Information</h2>

        <div>
          <label className="block text-sm font-medium mb-2">Email</label>
          <input
            type="email"
            value={user.email}
            disabled
            className="w-full px-3 py-2 border border-input rounded-md bg-muted"
          />
          <p className="text-xs text-muted-foreground mt-1">
            Email cannot be changed
          </p>
        </div>

        <div>
          <label className="block text-sm font-medium mb-2">Name</label>
          <input
            type="text"
            value={name}
            onChange={(e) => setName(e.target.value)}
            className="w-full px-3 py-2 border border-input rounded-md bg-background"
            placeholder="Your name"
          />
        </div>

        <div>
          <label className="block text-sm font-medium mb-2">Member Since</label>
          <input
            type="text"
            value={new Date(user.createdAt).toLocaleDateString()}
            disabled
            className="w-full px-3 py-2 border border-input rounded-md bg-muted"
          />
        </div>

        <Button onClick={handleSave} disabled={saving}>
          {saving ? "Saving..." : "Save Changes"}
        </Button>
      </div>
    </div>
  );
}

