'use client';

import { FormEvent, useState } from 'react';
import Link from 'next/link';

type AuthFormProps = { mode: 'login' | 'register' };

type ApiResponse = { message?: string; error?: string; codeRequired?: boolean; challengeId?: string; email?: string };

type Challenge = { challengeId: string; email: string };

export function AuthForm({ mode }: AuthFormProps) {
  const isRegister = mode === 'register';
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [loading, setLoading] = useState(false);
  const [challenge, setChallenge] = useState<Challenge | null>(null);
  const [code, setCode] = useState('');

  async function verify(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError('');
    if (!challenge) return;
    if (!/^\d{6}$/.test(code)) {
      setError('Masukkan 6 angka kode dari email.');
      return;
    }
    setLoading(true);
    try {
      const response = await fetch('/api/auth/verify-code', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ challengeId: challenge.challengeId, code }),
      });
      const result = await response.json().catch(() => ({})) as ApiResponse;
      if (!response.ok) {
        setError(result.message ?? 'Kode salah atau sudah kedaluwarsa.');
        return;
      }
      setChallenge(null);
      setCode('');
      setNotice('Login berhasil. Sesi Anda tersimpan dengan aman.');
    } catch {
      setError('Tidak dapat terhubung ke layanan. Periksa koneksi lalu coba lagi.');
    } finally {
      setLoading(false);
    }
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError('');
    setNotice('');

    if (isRegister && !name.trim()) {
      setError('Nama wajib diisi.');
      return;
    }
    if (!email.trim() || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      setError('Masukkan alamat email yang valid.');
      return;
    }
    if (!password) {
      setError('Kata sandi wajib diisi.');
      return;
    }
    if (isRegister && (password.length < 8 || password.length > 128)) {
      setError('Kata sandi harus terdiri dari 8 sampai 128 karakter.');
      return;
    }
    if (isRegister && name.trim().length > 100) {
      setError('Nama maksimal 100 karakter.');
      return;
    }

    setLoading(true);
    try {
      const response = await fetch(`/api/auth/${mode}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(isRegister
          ? { name: name.trim(), email: email.trim(), password }
          : { email: email.trim(), password }),
      });
      const result = await response.json().catch(() => ({})) as ApiResponse;
      if (!response.ok) {
        setError(result.message ?? result.error ?? 'Permintaan gagal. Silakan coba lagi.');
        return;
      }

      if (result.codeRequired && result.challengeId) {
        // Both login and register continue with the code the API emailed.
        setChallenge({ challengeId: result.challengeId, email: result.email ?? email.trim() });
        setPassword('');
        setNotice(result.message ?? 'Kode 6 angka sudah dikirim ke email Anda.');
      } else {
        setError('Respons layanan tidak dikenali. Silakan coba lagi.');
      }
    } catch {
      setError('Tidak dapat terhubung ke layanan. Periksa koneksi lalu coba lagi.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="auth-layout">
      <section className="auth-intro" aria-label="Tentang Motor Intelligence Platform">
        <Link className="brand" href="/login" aria-label="Motor Intelligence Platform">
          <span className="brand-mark" aria-hidden="true">M</span>
          <span>motor<span className="brand-light">care</span></span>
        </Link>
        <div className="intro-copy">
          <p className="eyebrow">RAWAT MOTOR, LEBIH TENANG</p>
          <h1>Perjalanan baik dimulai dari motor yang terawat.</h1>
          <p className="intro-description">Satu akun untuk mulai merawat motor dan mencatat perjalanannya.</p>
        </div>
        <p className="intro-footer">Motor Intelligence Platform</p>
      </section>

      <section className="auth-panel">
        <div className="form-wrap">
          <div className="mobile-brand">
            <span className="brand-mark" aria-hidden="true">M</span>
            <span>motor<span className="brand-light">care</span></span>
          </div>
          <p className="eyebrow form-eyebrow">{isRegister ? 'MULAI DI SINI' : 'SELAMAT DATANG KEMBALI'}</p>
          <h2>{isRegister ? 'Buat akun' : 'Masuk ke akun'}</h2>
          <p className="form-description">
            {isRegister ? 'Daftar untuk mulai menggunakan Motor Intelligence Platform.' : 'Masuk untuk melanjutkan ke Motor Intelligence Platform.'}
          </p>

          {challenge ? (
            <form onSubmit={verify} noValidate>
              <p className="form-description">
                Masukkan kode 6 angka yang dikirim ke <strong>{challenge.email}</strong>. Kode berlaku 10 menit.
              </p>
              <label className="field">
                <span>Kode dari email</span>
                <input
                  autoComplete="one-time-code"
                  inputMode="numeric"
                  name="code"
                  maxLength={6}
                  placeholder="123456"
                  value={code}
                  onChange={(event) => setCode(event.target.value.replace(/\D/g, ''))}
                  required
                />
              </label>

              {error && <p className="form-message error-message" role="alert">{error}</p>}
              {notice && <p className="form-message success-message" role="status">{notice}</p>}

              <button className="submit-button" type="submit" disabled={loading}>
                {loading ? 'Mohon tunggu…' : 'Masuk'}
              </button>
              <button className="link-button" type="button" disabled={loading} onClick={() => { setChallenge(null); setCode(''); setNotice(''); setError(''); }}>
                Ganti email atau kirim ulang kode
              </button>
            </form>
          ) : (
          <form onSubmit={submit} noValidate>
            {isRegister && (
              <label className="field">
                <span>Nama lengkap</span>
                <input
                  autoComplete="name"
                  name="name"
                  placeholder="Nama Anda"
                  value={name}
                  onChange={(event) => setName(event.target.value)}
                  required
                />
              </label>
            )}
            <label className="field">
              <span>Email</span>
              <input
                autoComplete="email"
                name="email"
                type="email"
                placeholder="nama@email.com"
                value={email}
                onChange={(event) => setEmail(event.target.value)}
                required
              />
            </label>
            <label className="field">
              <span>Kata sandi</span>
              <input
                autoComplete={isRegister ? 'new-password' : 'current-password'}
                name="password"
                type="password"
                placeholder="Masukkan kata sandi"
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                required
              />
            </label>

            {error && <p className="form-message error-message" role="alert">{error}</p>}
            {notice && <p className="form-message success-message" role="status">{notice}</p>}

            <button className="submit-button" type="submit" disabled={loading}>
              {loading ? 'Mohon tunggu…' : isRegister ? 'Buat akun' : 'Masuk'}
            </button>
          </form>
          )}

          <p className="switch-mode">
            {isRegister ? 'Sudah punya akun?' : 'Belum punya akun?'}{' '}
            <Link href={isRegister ? '/login' : '/register'}>{isRegister ? 'Masuk' : 'Daftar'}</Link>
          </p>
          <p className="privacy-note">Dengan melanjutkan, data akun Anda diproses dengan aman.</p>
        </div>
      </section>
    </main>
  );
}
