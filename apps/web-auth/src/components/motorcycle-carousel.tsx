'use client';

import Image, { StaticImageData } from 'next/image';
import { useCallback, useEffect, useRef, useState } from 'react';
import motorcycle01 from '@/assets/motorcycles/motorcycle_01.png';
import motorcycle02 from '@/assets/motorcycles/motorcycle_02.png';
import motorcycle03 from '@/assets/motorcycles/motorcycle_03.png';
import motorcycle04 from '@/assets/motorcycles/motorcycle_04.png';

/** Same four Honda catalog images as the Flutter auth carousel (mobile_app/assets/images/motorcycles). */
const slides: Array<{ src: StaticImageData; alt: string }> = [
  { src: motorcycle01, alt: 'Honda PCX 160' },
  { src: motorcycle02, alt: 'Honda Vario 125' },
  { src: motorcycle03, alt: 'Honda Scoopy' },
  { src: motorcycle04, alt: 'Honda Genio' },
];

const AUTOPLAY_MS = 4000;

/**
 * Auto-advancing carousel: native scroll-snap does swipe and smooth movement; the timer
 * moves every 4 s, pauses while the pointer or keyboard focus is on it, and stays off
 * for users who prefer reduced motion.
 */
export function MotorcycleCarousel() {
  const track = useRef<HTMLDivElement>(null);
  const [current, setCurrent] = useState(0);
  const [paused, setPaused] = useState(false);
  const [reducedMotion, setReducedMotion] = useState(false);

  useEffect(() => {
    const query = window.matchMedia('(prefers-reduced-motion: reduce)');
    setReducedMotion(query.matches);
    const update = () => setReducedMotion(query.matches);
    query.addEventListener('change', update);
    return () => query.removeEventListener('change', update);
  }, []);

  const goTo = useCallback((index: number) => {
    const element = track.current;
    if (!element) return;
    const next = (index + slides.length) % slides.length;
    element.scrollTo({ left: next * element.clientWidth });
  }, []);

  useEffect(() => {
    if (paused || reducedMotion) return;
    const timer = window.setInterval(() => goTo(current + 1), AUTOPLAY_MS);
    return () => window.clearInterval(timer);
  }, [current, paused, reducedMotion, goTo]);

  function onScroll() {
    const element = track.current;
    if (!element || !element.clientWidth) return;
    const index = Math.round(element.scrollLeft / element.clientWidth);
    if (index !== current) setCurrent(index);
  }

  return (
    <div
      className="carousel"
      onPointerEnter={() => setPaused(true)}
      onPointerLeave={() => setPaused(false)}
      onFocus={() => setPaused(true)}
      onBlur={() => setPaused(false)}
    >
      <div
        ref={track}
        className="track"
        tabIndex={0}
        role="region"
        aria-roledescription="carousel"
        aria-label="Gambar motor, geser untuk melihat"
        onScroll={onScroll}
        onKeyDown={(event) => {
          if (event.key === 'ArrowRight') goTo(current + 1);
          if (event.key === 'ArrowLeft') goTo(current - 1);
        }}
      >
        {slides.map((slide, index) => (
          <div
            key={slide.alt}
            className={`slide${index === current ? ' on' : ''}`}
            role="group"
            aria-roledescription="slide"
            aria-label={`${index + 1} dari ${slides.length}`}
            aria-hidden={index !== current}
          >
            <Image src={slide.src} alt={slide.alt} priority={index === 0} sizes="(max-width: 820px) 90vw, 560px" draggable={false} />
          </div>
        ))}
      </div>
      <button type="button" className="arrow left" aria-label="Gambar sebelumnya" onClick={() => goTo(current - 1)}>‹</button>
      <button type="button" className="arrow right" aria-label="Gambar berikutnya" onClick={() => goTo(current + 1)}>›</button>
      <div className="dots">
        {slides.map((slide, index) => (
          <button
            key={slide.alt}
            type="button"
            aria-label={`Tampilkan gambar ${index + 1}`}
            aria-current={index === current}
            onClick={() => goTo(index)}
          />
        ))}
      </div>
    </div>
  );
}
