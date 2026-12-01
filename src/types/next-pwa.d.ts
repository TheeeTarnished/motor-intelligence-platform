declare module 'next-pwa' {
  import type { NextConfig } from 'next';

  interface PWAOptions {
    dest: string;
    disable?: boolean;
    register?: boolean;
    skipWaiting?: boolean;
    runtimeCaching?: Array<Record<string, unknown>>;
  }

  export default function withPWA(options: PWAOptions): (config: NextConfig) => NextConfig;
}
