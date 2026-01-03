# Trading AI Analysis Application

An AI-powered trading analysis application with support for Forex, Metals, Crypto, and Stocks markets. Features dual AI provider support (Anthropic + OpenAI), extensive memory system, and real-time market data integration via Polygon API.

## Features

- 🔐 User authentication and session management
- 🤖 Dual AI provider support (Anthropic Claude + OpenAI GPT)
- 📊 Real-time market data (Forex, Metals, Crypto, Stocks)
- 📈 Candlestick chart visualization with TradingView Lightweight Charts
- 💬 AI conversation system with memory
- 📝 Journal for AI logs and user documents
- 📚 Strategies, tools, and playbooks management
- 🧠 Vector-based memory system for AI learning
- 📖 Pre-built ICT and Scalping knowledge base

## Tech Stack

- **Framework**: Next.js 14+ with TypeScript
- **Database**: PostgreSQL with Drizzle ORM
- **Vector DB**: ChromaDB (local) or Pinecone (production)
- **AI Providers**: Anthropic Claude, OpenAI GPT
- **Market Data**: Polygon API
- **Charts**: TradingView Lightweight Charts
- **Auth**: NextAuth.js
- **Styling**: Tailwind CSS + Radix UI

## Getting Started

### Prerequisites

- Node.js 18+ and npm/yarn
- PostgreSQL database
- API keys for:
  - Anthropic API
  - OpenAI API
  - Polygon API
  - (Optional) Pinecone API for production vector DB

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd trading-ai-app
```

2. Install dependencies:
```bash
npm install
```

3. Set up environment variables:
```bash
cp .env.example .env.local
```

4. Fill in your API keys and database URL in `.env.local`:
   - `DATABASE_URL` - PostgreSQL connection string
   - `NEXTAUTH_SECRET` - Generate with `openssl rand -base64 32`
   - `ANTHROPIC_API_KEY` - Your Anthropic API key
   - `OPENAI_API_KEY` - Your OpenAI API key
   - `POLYGON_API_KEY` - Your Polygon API key

5. Set up the database:
```bash
npm run db:generate
npm run db:push
```

6. Run the development server:
```bash
npm run dev
```

7. Open [http://localhost:3000](http://localhost:3000) in your browser

## Project Structure

```
trading-ai-app/
├── app/                    # Next.js app directory
│   ├── (auth)/            # Authentication routes
│   ├── (dashboard)/       # Protected dashboard routes
│   └── api/               # API routes
├── components/             # React components
│   ├── layout/            # Layout components (Sidebar, Header)
│   ├── ai/                # AI chat components
│   ├── markets/           # Market data components
│   └── ui/                # UI components
├── lib/                    # Utility libraries
│   ├── db/                # Database schema and client
│   ├── vector/            # Vector DB utilities
│   ├── ai/                # AI providers and memory
│   ├── markets/           # Market data integration
│   └── auth/              # Authentication utilities
├── tests/                  # Test files
│   ├── unit/              # Unit tests
│   ├── integration/       # Integration tests
│   └── e2e/              # E2E tests
└── README.md
```

## Available Scripts

- `npm run dev` - Start development server
- `npm run build` - Build for production
- `npm start` - Start production server
- `npm run lint` - Run ESLint
- `npm test` - Run tests
- `npm run db:generate` - Generate database migrations
- `npm run db:push` - Push schema changes to database
- `npm run db:studio` - Open Drizzle Studio

## Testing

Run tests with:
```bash
npm test
```

Run tests with UI:
```bash
npm run test:ui
```

## Documentation

- [API Documentation](./API_DOCUMENTATION.md) - Complete API reference
- [Knowledge Base Guide](./KNOWLEDGE_BASE_GUIDE.md) - How to contribute to the knowledge base
- [Deployment Guide](./DEPLOYMENT.md) - Production deployment instructions

## Key Features Explained

### AI Memory System

The application uses a vector database (ChromaDB or Pinecone) to store and retrieve relevant context from:
- Previous conversations
- Journal entries
- Trading strategies
- Tools and playbooks

This allows the AI to provide contextually relevant responses based on your trading history and preferences.

### Knowledge Base

Pre-built knowledge includes:
- **ICT (Inner Circle Trader)**: Order Blocks, Fair Value Gaps, Liquidity Pools, Market Structure, Killzones, etc.
- **Scalping**: Entry techniques, risk management, market conditions, indicators, psychology, etc.

See [Knowledge Base Guide](./KNOWLEDGE_BASE_GUIDE.md) for details on contributing.

### Market Data

Real-time market data is fetched from Polygon API and cached for performance. Supports:
- Forex pairs
- Precious metals
- Cryptocurrencies
- Stocks

Charts are rendered using TradingView Lightweight Charts with ICT pattern detection (Order Blocks, Fair Value Gaps).

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests if applicable
5. Submit a pull request

## License

MIT

## Support

For issues and questions, please open an issue on GitHub.

