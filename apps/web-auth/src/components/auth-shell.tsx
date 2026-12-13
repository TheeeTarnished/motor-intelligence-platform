import { ReactNode } from 'react';
import { MotorcycleCarousel } from './motorcycle-carousel';

/** Green shield with a motorcycle glyph, as in the Flutter AuthLogo. */
export function BrandLogo() {
  return (
    <div className="logo">
      <span className="mark" aria-hidden="true">
        <svg viewBox="0 0 24 24" fill="#fff">
          <path d="M19.44 9.03 15.41 5H11v2h3.59l2 2H5c-2.8 0-5 2.2-5 5s2.2 5 5 5c2.46 0 4.45-1.69 4.9-4h1.65l2.77-2.77c-.21.54-.32 1.14-.32 1.77 0 2.8 2.2 5 5 5s5-2.2 5-5c0-2.65-1.97-4.77-4.56-4.97ZM7.82 15C7.4 16.15 6.28 17 5 17c-1.63 0-3-1.37-3-3s1.37-3 3-3c1.28 0 2.4.85 2.82 2H5v2h2.82ZM19 17c-1.66 0-3-1.34-3-3s1.34-3 3-3 3 1.34 3 3-1.34 3-3 3Z" />
        </svg>
      </span>
      Motor Intelligence
    </div>
  );
}

/**
 * Two-column auth page: navy panel with logo, tagline and the motorcycle carousel, form on
 * the right. On narrow screens the panel sits on top; `compactOnMobile` hides the carousel
 * there so register, code and reset forms stay close to the top.
 */
export function AuthShell({ children, compactOnMobile = false }: { children: ReactNode; compactOnMobile?: boolean }) {
  return (
    <div className="stage">
      <main className={`page${compactOnMobile ? ' compact' : ''}`}>
        <aside className="side" aria-label="Tentang Motor Intelligence Platform">
          <BrandLogo />
          <div>
            <h1>Jaga Motor Anda</h1>
            <p className="sub">Tetap Sehat &amp; Aman</p>
          </div>
          <p className="desc">Pantau kondisi komponen, dapatkan rekomendasi tepat, dan hindari kerusakan sebelum terjadi.</p>
          <MotorcycleCarousel />
        </aside>
        <section className="main">
          <div className="card">{children}</div>
        </section>
      </main>
    </div>
  );
}
