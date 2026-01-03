export default function DashboardPage() {
  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-3xl font-bold">Dashboard</h1>
        <p className="text-muted-foreground mt-2">
          Welcome to your Trading AI Analysis Dashboard
        </p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <div className="p-6 bg-card rounded-lg border border-border">
          <h2 className="text-lg font-semibold mb-2">Markets</h2>
          <p className="text-muted-foreground text-sm">
            Analyze Forex, Metals, Crypto, and Stocks markets
          </p>
        </div>

        <div className="p-6 bg-card rounded-lg border border-border">
          <h2 className="text-lg font-semibold mb-2">Conversations</h2>
          <p className="text-muted-foreground text-sm">
            Chat with AI about market analysis
          </p>
        </div>

        <div className="p-6 bg-card rounded-lg border border-border">
          <h2 className="text-lg font-semibold mb-2">Journal</h2>
          <p className="text-muted-foreground text-sm">
            Review AI logs and your documents
          </p>
        </div>
      </div>
    </div>
  );
}

