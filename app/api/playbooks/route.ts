import { NextRequest, NextResponse } from "next/server";
import { getCurrentUser } from "@/lib/auth/session";
import { db } from "@/lib/db/client";
import { playbooks } from "@/lib/db/schema";
import { eq } from "drizzle-orm";

export async function GET(_request: NextRequest) {
  try {
    const user = await getCurrentUser();
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const allPlaybooks = await db
      .select()
      .from(playbooks)
      .orderBy(playbooks.updatedAt);
    
    const userPlaybooks = allPlaybooks.filter((p) => p.userId === user.id);

    return NextResponse.json({ playbooks: userPlaybooks });
  } catch (error) {
    console.error("Error fetching playbooks:", error);
    return NextResponse.json(
      { error: "Internal server error" },
      { status: 500 }
    );
  }
}

export async function POST(request: NextRequest) {
  try {
    const user = await getCurrentUser();
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const body = await request.json();
    const { name, description, content, category } = body;

    if (!name || !content) {
      return NextResponse.json(
        { error: "Name and content are required" },
        { status: 400 }
      );
    }

    const userId = user.id || "";
    const [newPlaybook] = await db
      .insert(playbooks)
      .values({
        userId: userId,
        name,
        description: description || null,
        content,
        category: category || null,
      })
      .returning();

    return NextResponse.json({ playbook: newPlaybook }, { status: 201 });
  } catch (error) {
    console.error("Error creating playbook:", error);
    return NextResponse.json(
      { error: "Internal server error" },
      { status: 500 }
    );
  }
}

