import type { Metadata, Viewport } from 'next';
import localFont from 'next/font/local';
import './globals.css';

// Same Plus Jakarta Sans files the Flutter app bundles (SIL OFL, see fonts/OFL.txt).
const jakarta = localFont({
  src: [
    { path: './fonts/PlusJakartaSans-Regular.ttf', weight: '400' },
    { path: './fonts/PlusJakartaSans-Medium.ttf', weight: '500' },
    { path: './fonts/PlusJakartaSans-SemiBold.ttf', weight: '600' },
    { path: './fonts/PlusJakartaSans-Bold.ttf', weight: '700' },
    { path: './fonts/PlusJakartaSans-ExtraBold.ttf', weight: '800' },
  ],
  variable: '--font-jakarta',
  display: 'swap',
});

export const metadata: Metadata = {
  title: 'Motor Intelligence — Masuk atau Daftar',
  description: 'Daftar atau masuk ke Motor Intelligence Platform.',
};

export const viewport: Viewport = { themeColor: '#102B55' };

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="id" className={jakarta.variable}>
      <body>{children}</body>
    </html>
  );
}
