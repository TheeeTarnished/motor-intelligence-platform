import { NextRequest, NextResponse } from 'next/server';
import type { NextMiddleware } from 'next/server';

export const middleware: NextMiddleware = async (request: NextRequest) => {
  const { pathname } = request.nextUrl;

  // Public pages and endpoints. Health must remain reachable for monitoring,
  // and registration/login are public by design.
  if (
    pathname === '/login' ||
    pathname === '/register' ||
    pathname === '/api/v1/health' ||
    pathname === '/api/v1/auth/login' ||
    pathname === '/api/v1/auth/register'
  ) {
    return NextResponse.next();
  }

  // Protected routes
  if (pathname.startsWith('/api/') || pathname.startsWith('/dashboard') || pathname.startsWith('/admin')) {
    const token = request.cookies.get('auth_token')?.value;

    if (!token) {
      if (pathname.startsWith('/api/')) {
        return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });
      }
      return NextResponse.redirect(new URL('/login', request.url));
    }
  }

  return NextResponse.next();
};

export const config = {
  matcher: ['/api/:path*', '/dashboard/:path*', '/admin/:path*'],
};
