import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  output: "standalone", // a small self-contained server for the Docker image
  // Local `npm run dev` only: send /api to the API. In Docker/Kubernetes the gateway does this.
  async rewrites() {
    const api = process.env.API_DEV_URL;
    return api ? [{ source: "/api/:path*", destination: `${api}/api/:path*` }] : [];
  },
};

export default nextConfig;
