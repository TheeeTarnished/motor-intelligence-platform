'use client';

import { FormEvent, useState } from 'react';
import Link from 'next/link';
import { AuthShell } from './auth-shell';
import { CodeInput, EMAIL_PATTERN, FormMessage, Icons, NETWORK_ERROR, PasswordField, Steps, TextField, postJson } from './fields';

/** Step 1: ask the API to email a reset code. Step 2: code + new password. Then back to login. */
export function ForgotPasswordForm() {
  const [step, setStep] = useState<'email' | 'reset' | 'done'>('email');
  const [email, setEmail] = useState('');
  const [code, setCode] = useState('');
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [loading, setLoading] = useState(false);

  async function requestCode(event?: FormEvent<HTMLFormElement>) {
    event?.preventDefault();
    setError('');
    setNotice('');
    if (!EMAIL_PATTERN.test(email.trim())) return setError('Masukkan alamat email yang valid.');
    setLoading(true);
    try {
      const { ok, data } = await postJson('/api/auth/forgot-password', { email: email.trim() });
      if (!ok) return setError(data.message ?? 'Kode belum dapat dikirim. Silakan coba lagi.');
      // The API answers the same for unknown emails; only a resend gets an extra line.
      if (step === 'reset') setNotice('Kode baru sudah dikirim jika email terdaftar.');
      setStep('reset');
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setLoading(false);
    }
  }

  async function resetPassword(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError('');
    setNotice('');
    if (!/^\d{6}$/.test(code)) return setError('Masukkan 6 angka kode dari email.');
    if (password.length < 8 || password.length > 128) return setError('Kata sandi harus terdiri dari 8 sampai 128 karakter.');
    if (confirmPassword !== password) return setError('Konfirmasi kata sandi tidak sama.');
    setLoading(true);
    try {
      const { ok, data } = await postJson('/api/auth/reset-password', { email: email.trim(), code, password });
      if (!ok) return setError(data.message ?? 'Kode salah atau sudah kedaluwarsa.');
      setPassword('');
      setConfirmPassword('');
      setNotice(data.message ?? 'Kata sandi baru tersimpan. Silakan masuk.');
      setStep('done');
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setLoading(false);
    }
  }

  if (step === 'done') {
    return (
      <AuthShell compactOnMobile>
        <div className="badge success" aria-hidden="true">{Icons.check}</div>
        <h2>Kata sandi diganti</h2>
        <p className="lead" role="status">{notice}</p>
        <Link className="btn primary" href="/login">Masuk</Link>
      </AuthShell>
    );
  }

  return (
    <AuthShell compactOnMobile>
      <Link className="back" href="/login">← Kembali ke halaman masuk</Link>
      <Steps current={step === 'email' ? 1 : 2} />
      <h2>Lupa Kata Sandi</h2>
      <p className="lead">Masukkan email akun Anda. Kami kirim kode untuk membuat kata sandi baru. Setelah diganti, akun keluar dari semua perangkat.</p>
      {step === 'email' ? (
        <form onSubmit={requestCode} noValidate>
          <TextField label="Email" icon={Icons.mail} name="email" type="email" autoComplete="email" placeholder="nama@email.com" value={email} onChange={(event) => setEmail(event.target.value)} required />
          <FormMessage error={error} />
          <button className="btn primary" type="submit" disabled={loading}>{loading ? 'Mohon tunggu…' : 'Kirim Kode'}</button>
        </form>
      ) : (
        <form onSubmit={resetPassword} noValidate>
          <p className="note">Jika terdaftar, kode dikirim ke <strong>{email.trim()}</strong>. Kode berlaku 30 menit.</p>
          <div className="field">
            <span className="field-label">Kode 6 angka</span>
            <CodeInput value={code} onChange={setCode} disabled={loading} />
          </div>
          <PasswordField label="Kata sandi baru" name="password" autoComplete="new-password" placeholder="Minimal 8 karakter" value={password} onChange={(event) => setPassword(event.target.value)} required />
          <PasswordField label="Ulangi kata sandi baru" icon={Icons.shield} toggle={false} name="confirmPassword" autoComplete="new-password" placeholder="Ulangi kata sandi" value={confirmPassword} onChange={(event) => setConfirmPassword(event.target.value)} required />
          <FormMessage error={error} notice={notice} />
          <button className="btn green" type="submit" disabled={loading}>{loading ? 'Mohon tunggu…' : 'Simpan Kata Sandi Baru'}</button>
          <p className="alt">
            <button className="text-link" type="button" disabled={loading} onClick={() => requestCode()}>Belum dapat kode? Kirim ulang</button>
          </p>
        </form>
      )}
    </AuthShell>
  );
}
