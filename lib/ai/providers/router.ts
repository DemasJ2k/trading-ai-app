import { AnthropicClient, AnthropicMessage } from "./anthropic";
import { OpenAIClient, OpenAIMessage } from "./openai";

export type AIProvider = "anthropic" | "openai";

export interface UnifiedMessage {
  role: "user" | "assistant" | "system";
  content: string;
}

export interface UnifiedResponse {
  content: string;
  provider: AIProvider;
  usage?: {
    inputTokens?: number;
    outputTokens?: number;
    promptTokens?: number;
    completionTokens?: number;
    totalTokens?: number;
  };
}

export class AIProviderRouter {
  private anthropicClient: AnthropicClient;
  private openaiClient: OpenAIClient;
  private defaultProvider: AIProvider;

  constructor(
    anthropicApiKey?: string,
    openaiApiKey?: string,
    defaultProvider: AIProvider = "anthropic"
  ) {
    this.anthropicClient = new AnthropicClient(anthropicApiKey);
    this.openaiClient = new OpenAIClient(openaiApiKey);
    this.defaultProvider = defaultProvider;
  }

  async chat(
    messages: UnifiedMessage[],
    provider?: AIProvider,
    systemPrompt?: string,
    model?: string
  ): Promise<UnifiedResponse> {
    const selectedProvider = provider || this.defaultProvider;

    try {
      if (selectedProvider === "anthropic") {
        const anthropicMessages: AnthropicMessage[] = messages
          .filter((msg) => msg.role !== "system")
          .map((msg) => ({
            role: msg.role as "user" | "assistant",
            content: msg.content,
          }));

        const system = systemPrompt || messages.find((m) => m.role === "system")?.content;

        const response = await this.anthropicClient.chat(
          anthropicMessages,
          system,
          model
        );

        return {
          content: response.content,
          provider: "anthropic",
          usage: response.usage
            ? {
                inputTokens: response.usage.inputTokens,
                outputTokens: response.usage.outputTokens,
              }
            : undefined,
        };
      } else {
        const openaiMessages: OpenAIMessage[] = messages.map((msg) => ({
          role: msg.role,
          content: msg.content,
        }));

        if (systemPrompt) {
          openaiMessages.unshift({
            role: "system",
            content: systemPrompt,
          });
        }

        const response = await this.openaiClient.chat(openaiMessages, model);

        return {
          content: response.content,
          provider: "openai",
          usage: response.usage
            ? {
                promptTokens: response.usage.promptTokens,
                completionTokens: response.usage.completionTokens,
                totalTokens: response.usage.totalTokens,
              }
            : undefined,
        };
      }
    } catch (error) {
      if (selectedProvider === "anthropic") {
        console.warn("Anthropic failed, falling back to OpenAI:", error);
        return this.chat(messages, "openai", systemPrompt, model);
      } else {
        console.warn("OpenAI failed, falling back to Anthropic:", error);
        return this.chat(messages, "anthropic", systemPrompt, model);
      }
    }
  }

  setDefaultProvider(provider: AIProvider): void {
    this.defaultProvider = provider;
  }
}

