import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  output: "standalone",
  basePath: "/kitchen", // served at https://<host>/kitchen behind the gateway
  async rewrites() {
    const api = process.env.API_DEV_URL;
    return api ? [{ source: "/api/:path*", destination: `${api}/api/:path*`, basePath: false }] : [];
  },
};

export default nextConfig;
