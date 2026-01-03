/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  experimental: {
    serverActions: {
      bodySizeLimit: "2mb",
    },
  },
  images: {
    domains: [],
  },
  webpack: (config, { isServer }) => {
    if (isServer) {
      config.externals = config.externals || [];
      config.externals.push({
        "chromadb": "commonjs chromadb",
        "@xenova/transformers": "commonjs @xenova/transformers",
        "chromadb-default-embed": "commonjs chromadb-default-embed",
      });
    }
    return config;
  },
};

module.exports = nextConfig;

