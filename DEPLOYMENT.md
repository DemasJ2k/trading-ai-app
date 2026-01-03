# Deployment Guide

## Prerequisites

- Node.js 18+ installed
- PostgreSQL database
- API keys for:
  - Anthropic API
  - OpenAI API
  - Polygon API
  - (Optional) Pinecone API for production vector DB

## Environment Setup

1. Copy `.env.example` to `.env.local`:
```bash
cp .env.example .env.local
```

2. Fill in all required environment variables in `.env.local`

3. Generate NextAuth secret:
```bash
openssl rand -base64 32
```
Add this to `NEXTAUTH_SECRET` in `.env.local`

## Database Setup

1. Create PostgreSQL database:
```sql
CREATE DATABASE trading_ai_db;
```

2. Update `DATABASE_URL` in `.env.local`:
```
DATABASE_URL=postgresql://user:password@localhost:5432/trading_ai_db
```

3. Run migrations:
```bash
npm run db:generate
npm run db:push
```

## Vector Database Setup

### Option 1: ChromaDB (Local Development)

ChromaDB will automatically create a local database at the path specified in `CHROMA_DB_PATH`.

### Option 2: Pinecone (Production)

1. Create a Pinecone account and get your API key
2. Create an index named `trading-ai-memory`
3. Set environment variables:
```
PINECONE_API_KEY=your-key
PINECONE_ENVIRONMENT=your-environment
PINECONE_INDEX_NAME=trading-ai-memory
```

## Local Development

1. Install dependencies:
```bash
npm install
```

2. Run development server:
```bash
npm run dev
```

3. Open [http://localhost:3000](http://localhost:3000)

## Production Build

1. Build the application:
```bash
npm run build
```

2. Start production server:
```bash
npm start
```

## Deployment Platforms

### Vercel

1. Push code to GitHub
2. Import project in Vercel
3. Add environment variables in Vercel dashboard
4. Deploy

**Required Environment Variables:**
- `DATABASE_URL`
- `NEXTAUTH_URL`
- `NEXTAUTH_SECRET`
- `ANTHROPIC_API_KEY`
- `OPENAI_API_KEY`
- `POLYGON_API_KEY`
- `PINECONE_API_KEY` (if using Pinecone)

### Docker

1. Create `Dockerfile`:
```dockerfile
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build
EXPOSE 3000
CMD ["npm", "start"]
```

2. Build and run:
```bash
docker build -t trading-ai-app .
docker run -p 3000:3000 --env-file .env.local trading-ai-app
```

### Self-Hosted

1. Set up a server with Node.js 18+
2. Clone the repository
3. Install dependencies and build
4. Use PM2 or similar to run the application:
```bash
npm install -g pm2
pm2 start npm --name "trading-ai" -- start
```

## Database Migrations

When deploying updates that include schema changes:

1. Generate new migrations:
```bash
npm run db:generate
```

2. Apply migrations:
```bash
npm run db:migrate
```

## Monitoring

- Set up error tracking (e.g., Sentry)
- Monitor API usage and costs
- Set up database backups
- Monitor vector DB usage (if using Pinecone)

## Security Considerations

1. **API Keys**: Never commit API keys to version control
2. **Database**: Use strong passwords and restrict access
3. **NextAuth Secret**: Use a strong, random secret
4. **HTTPS**: Always use HTTPS in production
5. **Rate Limiting**: Consider implementing rate limiting for API routes

## Troubleshooting

### Database Connection Issues
- Verify `DATABASE_URL` is correct
- Check database is accessible from deployment environment
- Ensure database user has proper permissions

### Vector DB Issues
- Verify API keys are correct
- Check vector DB service is accessible
- For ChromaDB, ensure write permissions for the data directory

### Build Errors
- Clear `.next` directory and rebuild
- Check Node.js version matches requirements
- Verify all environment variables are set

