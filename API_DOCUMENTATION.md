# API Documentation

## Authentication

All protected endpoints require authentication via NextAuth.js session.

## Endpoints

### Conversations

#### GET `/api/conversations`
Get all conversations for the current user.

**Response:**
```json
{
  "conversations": [
    {
      "id": "uuid",
      "userId": "uuid",
      "title": "string",
      "aiProvider": "anthropic" | "openai",
      "createdAt": "timestamp",
      "updatedAt": "timestamp"
    }
  ]
}
```

#### POST `/api/conversations`
Create a new conversation.

**Body:**
```json
{
  "title": "string",
  "aiProvider": "anthropic" | "openai"
}
```

#### GET `/api/conversations/[id]`
Get a specific conversation with messages.

**Response:**
```json
{
  "conversation": { ... },
  "messages": [
    {
      "id": "uuid",
      "conversationId": "uuid",
      "role": "user" | "assistant",
      "content": "string",
      "createdAt": "timestamp"
    }
  ]
}
```

#### POST `/api/conversations/[id]/messages`
Send a message in a conversation and get AI response.

**Body:**
```json
{
  "content": "string"
}
```

**Response:**
```json
{
  "userMessage": { ... },
  "assistantMessage": { ... }
}
```

### Journal

#### GET `/api/journal`
Get all journal entries for the current user.

#### POST `/api/journal`
Create a new journal entry.

**Body:**
```json
{
  "title": "string",
  "content": "string",
  "type": "ai_log" | "user_document"
}
```

#### GET `/api/journal/[id]`
Get a specific journal entry.

#### PUT `/api/journal/[id]`
Update a journal entry.

#### DELETE `/api/journal/[id]`
Delete a journal entry.

### Strategies

#### GET `/api/strategies`
Get all strategies for the current user.

#### POST `/api/strategies`
Create a new strategy.

**Body:**
```json
{
  "name": "string",
  "description": "string",
  "content": "string",
  "category": "string"
}
```

#### GET `/api/strategies/[id]`
Get a specific strategy.

#### PUT `/api/strategies/[id]`
Update a strategy.

#### DELETE `/api/strategies/[id]`
Delete a strategy.

### Tools

#### GET `/api/tools`
Get all tools for the current user.

#### POST `/api/tools`
Create a new tool.

### Playbooks

#### GET `/api/playbooks`
Get all playbooks for the current user.

#### POST `/api/playbooks`
Create a new playbook.

### Settings

#### GET `/api/settings`
Get user settings.

#### PUT `/api/settings`
Update user settings.

**Body:**
```json
{
  "anthropicApiKey": "string",
  "openaiApiKey": "string",
  "polygonApiKey": "string",
  "preferredAiProvider": "anthropic" | "openai",
  "theme": "light" | "dark",
  "preferences": {}
}
```

### Markets

#### GET `/api/markets/data`
Get market data from Polygon API.

**Query Parameters:**
- `symbol`: Market symbol (e.g., "EURUSD", "BTCUSD")
- `marketType`: "forex" | "metals" | "crypto" | "stocks"
- `timeframe`: "1min" | "5min" | "15min" | "30min" | "1hour" | "4hour" | "1day" | "1week" | "1month"
- `from`: ISO date string
- `to`: ISO date string

**Response:**
```json
{
  "data": {
    "symbol": "string",
    "marketType": "string",
    "timeframe": "string",
    "candles": [
      {
        "timestamp": "number",
        "open": "number",
        "high": "number",
        "low": "number",
        "close": "number",
        "volume": "number"
      }
    ],
    "from": "string",
    "to": "string"
  }
}
```

