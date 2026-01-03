"use client";

import { useEffect, useState } from "react";
import { Button } from "@/components/ui/button";

interface Settings {
  anthropicApiKey: string | null;
  openaiApiKey: string | null;
  polygonApiKey: string | null;
  preferredAiProvider: string | null;
  theme: string | null;
}

export default function SettingsPage() {
  const [settings, setSettings] = useState<Settings>({
    anthropicApiKey: null,
    openaiApiKey: null,
    polygonApiKey: null,
    preferredAiProvider: "anthropic",
    theme: "light",
  });
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    fetchSettings();
  }, []);

  const fetchSettings = async () => {
    try {
      const response = await fetch("/api/settings");
      const data = await response.json();
      if (data.settings) {
        setSettings(data.settings);
      }
    } catch (error) {
      console.error("Error fetching settings:", error);
    } finally {
      setLoading(false);
    }
  };

  const handleSave = async () => {
    setSaving(true);
    try {
      const response = await fetch("/api/settings", {
        method: "PUT",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(settings),
      });

      if (response.ok) {
        alert("Settings saved successfully");
      } else {
        alert("Failed to save settings");
      }
    } catch (error) {
      console.error("Error saving settings:", error);
      alert("Failed to save settings");
    } finally {
      setSaving(false);
    }
  };

  if (loading) {
    return <div>Loading...</div>;
  }

  return (
    <div className="max-w-4xl mx-auto space-y-6">
      <div>
        <h1 className="text-3xl font-bold">Settings</h1>
        <p className="text-muted-foreground mt-2">
          Configure your application settings
        </p>
      </div>

      <div className="space-y-6">
        <div className="p-6 bg-card rounded-lg border border-border space-y-4">
          <h2 className="text-xl font-semibold">API Keys</h2>
          <p className="text-sm text-muted-foreground">
            Manage your API keys for AI providers and market data
          </p>

          <div>
            <label className="block text-sm font-medium mb-2">
              Anthropic API Key
            </label>
            <input
              type="password"
              value={settings.anthropicApiKey || ""}
              onChange={(e) =>
                setSettings({ ...settings, anthropicApiKey: e.target.value })
              }
              className="w-full px-3 py-2 border border-input rounded-md bg-background"
              placeholder="sk-ant-..."
            />
          </div>

          <div>
            <label className="block text-sm font-medium mb-2">
              OpenAI API Key
            </label>
            <input
              type="password"
              value={settings.openaiApiKey || ""}
              onChange={(e) =>
                setSettings({ ...settings, openaiApiKey: e.target.value })
              }
              className="w-full px-3 py-2 border border-input rounded-md bg-background"
              placeholder="sk-..."
            />
          </div>

          <div>
            <label className="block text-sm font-medium mb-2">
              Polygon API Key
            </label>
            <input
              type="password"
              value={settings.polygonApiKey || ""}
              onChange={(e) =>
                setSettings({ ...settings, polygonApiKey: e.target.value })
              }
              className="w-full px-3 py-2 border border-input rounded-md bg-background"
              placeholder="Your Polygon API key"
            />
          </div>
        </div>

        <div className="p-6 bg-card rounded-lg border border-border space-y-4">
          <h2 className="text-xl font-semibold">Preferences</h2>

          <div>
            <label className="block text-sm font-medium mb-2">
              Preferred AI Provider
            </label>
            <select
              value={settings.preferredAiProvider || "anthropic"}
              onChange={(e) =>
                setSettings({ ...settings, preferredAiProvider: e.target.value })
              }
              className="w-full px-3 py-2 border border-input rounded-md bg-background"
            >
              <option value="anthropic">Anthropic (Claude)</option>
              <option value="openai">OpenAI (GPT)</option>
            </select>
          </div>

          <div>
            <label className="block text-sm font-medium mb-2">Theme</label>
            <select
              value={settings.theme || "light"}
              onChange={(e) =>
                setSettings({ ...settings, theme: e.target.value })
              }
              className="w-full px-3 py-2 border border-input rounded-md bg-background"
            >
              <option value="light">Light</option>
              <option value="dark">Dark</option>
            </select>
          </div>
        </div>

        <Button onClick={handleSave} disabled={saving}>
          {saving ? "Saving..." : "Save Settings"}
        </Button>
      </div>
    </div>
  );
}

