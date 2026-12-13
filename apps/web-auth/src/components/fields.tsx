'use client';

import { ClipboardEvent, InputHTMLAttributes, KeyboardEvent, ReactNode, useId, useRef, useState } from 'react';

const stroke = { fill: 'none', stroke: 'currentColor', strokeWidth: 1.8, strokeLinecap: 'round', strokeLinejoin: 'round' } as const;

export const Icons = {
  mail: <svg viewBox="0 0 24 24" {...stroke} aria-hidden="true"><rect x="3" y="5" width="18" height="14" rx="3" /><path d="m4 7 8 6 8-6" /></svg>,
  lock: <svg viewBox="0 0 24 24" {...stroke} aria-hidden="true"><rect x="4" y="10" width="16" height="11" rx="3" /><path d="M8 10V7a4 4 0 0 1 8 0v3" /></svg>,
  user: <svg viewBox="0 0 24 24" {...stroke} aria-hidden="true"><circle cx="12" cy="8" r="4" /><path d="M4 21c1.5-4 4.5-6 8-6s6.5 2 8 6" /></svg>,
  shield: <svg viewBox="0 0 24 24" {...stroke} aria-hidden="true"><path d="M12 3 5 6v5c0 4.5 3 8.3 7 10 4-1.7 7-5.5 7-10V6l-7-3Z" /><path d="m9 12 2 2 4-4" /></svg>,
  eye: <svg viewBox="0 0 24 24" {...stroke} aria-hidden="true"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12Z" /><circle cx="12" cy="12" r="3" /></svg>,
  eyeOff: <svg viewBox="0 0 24 24" {...stroke} aria-hidden="true"><path d="M3 3l18 18" /><path d="M10.6 5.1A10.6 10.6 0 0 1 12 5c6.4 0 10 7 10 7a17 17 0 0 1-3.2 4.1M6.6 6.6C3.7 8.4 2 12 2 12s3.6 7 10 7a9.8 9.8 0 0 0 5.4-1.6" /><path d="M9.9 9.9a3 3 0 0 0 4.2 4.2" /></svg>,
  check: <svg viewBox="0 0 24 24" {...stroke} aria-hidden="true"><circle cx="12" cy="12" r="9" /><path d="m8 12 3 3 5-6" /></svg>,
};

type TextFieldProps = InputHTMLAttributes<HTMLInputElement> & { label: string; icon: ReactNode; hint?: ReactNode; trailing?: ReactNode };

export function TextField({ label, icon, hint, trailing, id, ...input }: TextFieldProps) {
  const autoId = useId();
  const inputId = id ?? autoId;
  return (
    <div className="field">
      <label htmlFor={inputId}>{label}</label>
      <div className="input">
        {icon}
        <input id={inputId} {...input} />
        {trailing}
      </div>
      {hint}
    </div>
  );
}

export function PasswordField(props: Omit<TextFieldProps, 'icon' | 'type' | 'trailing'> & { icon?: ReactNode; toggle?: boolean }) {
  const { icon = Icons.lock, toggle = true, ...rest } = props;
  const [visible, setVisible] = useState(false);
  return (
    <TextField
      {...rest}
      icon={icon}
      type={visible ? 'text' : 'password'}
      trailing={toggle ? (
        <button
          type="button"
          className="eye"
          aria-label={visible ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi'}
          aria-pressed={visible}
          onClick={() => setVisible((value) => !value)}
        >
          {visible ? Icons.eyeOff : Icons.eye}
        </button>
      ) : undefined}
    />
  );
}

/** 0-4: length, letters + digits, mixed case, symbol or 12+ characters. Only a visual hint. */
export function passwordStrength(value: string): number {
  let score = 0;
  if (value.length >= 8) score++;
  if (/[a-z]/i.test(value) && /\d/.test(value)) score++;
  if (/[A-Z]/.test(value) && /[a-z]/.test(value)) score++;
  if (/[^\w]/.test(value) || value.length >= 12) score++;
  return score;
}

const meterColors = ['#e57373', '#f0a24a', '#7fbf5a', '#25875B'];

export function PasswordMeter({ value }: { value: string }) {
  const score = passwordStrength(value);
  return (
    <div className="meter" aria-hidden="true">
      {[0, 1, 2, 3].map((index) => (
        <i key={index} style={index < score ? { background: meterColors[score - 1] } : undefined} />
      ))}
    </div>
  );
}

/** Six one-digit boxes that behave like one field: typing moves forward, backspace moves back, paste fills all. */
export function CodeInput({ value, onChange, disabled, autoFocus, label = 'Kode 6 angka' }: { value: string; onChange: (code: string) => void; disabled?: boolean; autoFocus?: boolean; label?: string }) {
  const refs = useRef<Array<HTMLInputElement | null>>([]);
  const digits = Array.from({ length: 6 }, (_, index) => value[index] ?? '');

  function setDigit(index: number, digit: string) {
    const next = digits.slice();
    next[index] = digit;
    onChange(next.join('').slice(0, 6));
  }

  function handleKey(index: number, event: KeyboardEvent<HTMLInputElement>) {
    if (event.key === 'Backspace' && !digits[index] && index > 0) {
      setDigit(index - 1, '');
      refs.current[index - 1]?.focus();
      event.preventDefault();
    }
    if (event.key === 'ArrowLeft' && index > 0) refs.current[index - 1]?.focus();
    if (event.key === 'ArrowRight' && index < 5) refs.current[index + 1]?.focus();
  }

  function handlePaste(event: ClipboardEvent<HTMLInputElement>) {
    event.preventDefault();
    const pasted = event.clipboardData.getData('text').replace(/\D/g, '').slice(0, 6);
    if (!pasted) return;
    onChange(pasted);
    refs.current[Math.min(pasted.length, 5)]?.focus();
  }

  return (
    <div className="code" role="group" aria-label={label}>
      {digits.map((digit, index) => (
        <input
          key={index}
          ref={(element) => { refs.current[index] = element; }}
          className={digit ? 'full' : undefined}
          inputMode="numeric"
          autoComplete={index === 0 ? 'one-time-code' : 'off'}
          maxLength={index === 0 ? 6 : 1}
          aria-label={`Angka ${index + 1}`}
          value={digit}
          disabled={disabled}
          autoFocus={autoFocus && index === 0}
          onFocus={(event) => event.target.select()}
          onChange={(event) => {
            const typed = event.target.value.replace(/\D/g, '');
            // Autofill of the whole code lands in one box.
            if (typed.length > 1) {
              onChange(typed.slice(0, 6));
              refs.current[Math.min(typed.length, 5)]?.focus();
              return;
            }
            setDigit(index, typed);
            if (typed && index < 5) refs.current[index + 1]?.focus();
          }}
          onKeyDown={(event) => handleKey(index, event)}
          onPaste={handlePaste}
        />
      ))}
    </div>
  );
}

export function Steps({ current }: { current: 1 | 2 }) {
  return (
    <div className="steps" role="img" aria-label={`Langkah ${current} dari 2`}>
      <span className="on" />
      <span className={current === 2 ? 'on' : undefined} />
    </div>
  );
}

export function FormMessage({ error, notice }: { error?: string; notice?: string }) {
  return (
    <>
      {error && <p className="form-message error-message" role="alert">{error}</p>}
      {notice && <p className="form-message success-message" role="status">{notice}</p>}
    </>
  );
}

export const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export async function postJson<T = { message?: string }>(path: string, body?: unknown): Promise<{ ok: boolean; data: T & { message?: string } }> {
  const response = await fetch(path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body ?? {}),
  });
  const data = await response.json().catch(() => ({})) as T & { message?: string };
  return { ok: response.ok, data };
}

export const NETWORK_ERROR = 'Tidak dapat terhubung ke layanan. Periksa koneksi lalu coba lagi.';
