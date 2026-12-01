import path from 'node:path';
import type { NextConfig } from 'next';

const nextConfig: NextConfig = {
  // Keep standalone builds contained to this app despite the monorepo lockfile.
  outputFileTracingRoot: path.join(__dirname),
};

export default nextConfig;
