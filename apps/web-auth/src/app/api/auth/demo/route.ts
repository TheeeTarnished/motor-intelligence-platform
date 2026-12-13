import { forwardSession } from '@/lib/auth';

export const runtime = 'nodejs';

/** "Akun Demo": the API signs in the shared demo account without a code (off in production). */
export async function POST() {
  return forwardSession('/auth/demo', {}, 'Akun demo tidak tersedia.');
}
