import ChatInterface from "@/components/ai/ChatInterface";

export default function ConversationPage({
  params,
}: {
  params: { id: string };
}) {
  return (
    <div className="h-full flex flex-col">
      <div className="mb-4">
        <h1 className="text-2xl font-bold">Conversation</h1>
      </div>
      <div className="flex-1 min-h-0">
        <ChatInterface conversationId={params.id} />
      </div>
    </div>
  );
}

