import { NextRequest, NextResponse } from "next/server";
import { getCurrentUser } from "@/lib/auth/session";
import { db } from "@/lib/db/client";
import { strategies } from "@/lib/db/schema";
import { eq, and } from "drizzle-orm";

export async function GET(
  request: NextRequest,
  { params }: { params: { id: string } }
) {
  try {
    const user = await getCurrentUser();
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const allStrategies = await db
      .select()
      .from(strategies)
      .where(eq(strategies.id, params.id));
    
    const strategy = allStrategies.filter((s) => s.userId === user.id);

    if (strategy.length === 0) {
      return NextResponse.json({ error: "Strategy not found" }, { status: 404 });
    }

    return NextResponse.json({ strategy: strategy[0] });
  } catch (error) {
    console.error("Error fetching strategy:", error);
    return NextResponse.json(
      { error: "Internal server error" },
      { status: 500 }
    );
  }
}

export async function PUT(
  request: NextRequest,
  { params }: { params: { id: string } }
) {
  try {
    const user = await getCurrentUser();
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const body = await request.json();
    const { name, description, content, category } = body;

    const existing = await db
      .select()
      .from(strategies)
      .where(eq(strategies.id, params.id))
      .limit(1);
    
    if (existing.length === 0 || existing[0].userId !== user.id) {
      return NextResponse.json(
        { error: "Strategy not found" },
        { status: 404 }
      );
    }

    const [updatedStrategy] = await db
      .update(strategies)
      .set({
        name,
        description,
        content,
        category,
        updatedAt: new Date(),
      })
      .where(eq(strategies.id, params.id))
      .returning();

    if (!updatedStrategy) {
      return NextResponse.json(
        { error: "Strategy not found" },
        { status: 404 }
      );
    }

    return NextResponse.json({ strategy: updatedStrategy });
  } catch (error) {
    console.error("Error updating strategy:", error);
    return NextResponse.json(
      { error: "Internal server error" },
      { status: 500 }
    );
  }
}

export async function DELETE(
  request: NextRequest,
  { params }: { params: { id: string } }
) {
  try {
    const user = await getCurrentUser();
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }

    const existing = await db
      .select()
      .from(strategies)
      .where(eq(strategies.id, params.id))
      .limit(1);
    
    if (existing.length === 0 || existing[0].userId !== user.id) {
      return NextResponse.json(
        { error: "Strategy not found" },
        { status: 404 }
      );
    }

    await db
      .delete(strategies)
      .where(eq(strategies.id, params.id));

    return NextResponse.json({ message: "Strategy deleted" });
  } catch (error) {
    console.error("Error deleting strategy:", error);
    return NextResponse.json(
      { error: "Internal server error" },
      { status: 500 }
    );
  }
}

