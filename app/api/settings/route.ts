import { NextRequest, NextResponse } from "next/server";
import { getCurrentUser } from "@/lib/auth/session";
import { db } from "@/lib/db/client";
import { settings } from "@/lib/db/schema";
import { eq } from "drizzle-orm";

export async function GET(_request: NextRequest) {
  try {
    const user = await getCurrentUser();
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const allSettings = await db
      .select()
      .from(settings);
    
    const userSettings = allSettings.filter((s) => s.userId === user.id);

    if (userSettings.length === 0) {
      // Create default settings
      const userId = user.id || "";
      const [newSettings] = await db
        .insert(settings)
        .values({
          userId: userId,
        })
        .returning();
      return NextResponse.json({ settings: newSettings });
    }

    return NextResponse.json({ settings: userSettings[0] });
  } catch (error) {
    console.error("Error fetching settings:", error);
    return NextResponse.json(
      { error: "Internal server error" },
      { status: 500 }
    );
  }
}

export async function PUT(request: NextRequest) {
  try {
    const user = await getCurrentUser();
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const body = await request.json();
    const {
      anthropicApiKey,
      openaiApiKey,
      polygonApiKey,
      preferredAiProvider,
      theme,
      preferences,
    } = body;

    const allSettings = await db
      .select()
      .from(settings);
    
    const existingSettings = allSettings.filter((s) => s.userId === user.id);

    if (existingSettings.length === 0) {
      const userId = user.id || "";
      const [newSettings] = await db
        .insert(settings)
        .values({
          userId: userId,
          anthropicApiKey: anthropicApiKey || null,
          openaiApiKey: openaiApiKey || null,
          polygonApiKey: polygonApiKey || null,
          preferredAiProvider: preferredAiProvider || null,
          theme: theme || null,
          preferences: preferences || null,
        })
        .returning();
      return NextResponse.json({ settings: newSettings });
    }

    const [updatedSettings] = await db
      .update(settings)
      .set({
        anthropicApiKey: anthropicApiKey !== undefined ? anthropicApiKey : existingSettings[0].anthropicApiKey,
        openaiApiKey: openaiApiKey !== undefined ? openaiApiKey : existingSettings[0].openaiApiKey,
        polygonApiKey: polygonApiKey !== undefined ? polygonApiKey : existingSettings[0].polygonApiKey,
        preferredAiProvider: preferredAiProvider || existingSettings[0].preferredAiProvider,
        theme: theme || existingSettings[0].theme,
        preferences: preferences || existingSettings[0].preferences,
        updatedAt: new Date(),
      })
      .where(eq(settings.id, existingSettings[0]?.id || ""))
      .returning();

    return NextResponse.json({ settings: updatedSettings });
  } catch (error) {
    console.error("Error updating settings:", error);
    return NextResponse.json(
      { error: "Internal server error" },
      { status: 500 }
    );
  }
}

