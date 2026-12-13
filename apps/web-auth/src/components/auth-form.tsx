'use client';

import { FormEvent, useEffect, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { AuthShell } from './auth-shell';
import { DeleteAccount } from './delete-account';
import {
  CodeInput, EMAIL_PATTERN, FormMessage, Icons, NETWORK_ERROR, PasswordField, PasswordMeter, Steps, TextField, postJson,
} from './fields';

type AuthFormProps = { mode: 'login' | 'register' };

type ChallengeResponse = { codeRequired?: boolean; challengeId?: string; email?: string };

type Challenge = { challengeId: string; email: string };

const RESEND_SECONDS = 60;

export function AuthForm({ mode }: AuthFormProps) {
  const isRegister = mode === 'register';
  const router = useRouter();
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [agreed, setAgreed] = useState(false);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [loading, setLoading] = useState(false);
  const [challenge, setChallenge] = useState<Challenge | null>(null);
  const [signedIn, setSignedIn] = useState(false);

  function startChallenge(result: ChallengeResponse, message?: string) {
    if (result.codeRequired && result.challengeId) {
      // Both login and register continue with the code the API emailed.
      setChallenge({ challengeId: result.challengeId, email: result.email ?? email.trim() });
      setPassword('');
      setConfirmPassword('');
      setNotice(message ?? 'Kode 6 angka sudah dikirim ke email Anda.');
    } else {
      setError('Respons layanan tidak dikenali. Silakan coba lagi.');
    }
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError('');
    setNotice('');

    if (isRegister && !name.trim()) return setError('Nama lengkap wajib diisi.');
    if (isRegister && name.trim().length > 100) return setError('Nama maksimal 100 karakter.');
    if (!email.trim() || !EMAIL_PATTERN.test(email.trim())) return setError('Masukkan alamat email yang valid.');
    if (!password) return setError('Kata sandi wajib diisi.');
    if (isRegister && (password.length < 8 || password.length > 128)) return setError('Kata sandi harus terdiri dari 8 sampai 128 karakter.');
    if (isRegister && confirmPassword !== password) return setError('Konfirmasi kata sandi tidak sama.');
    if (isRegister && !agreed) return setError('Centang persetujuan Syarat & Ketentuan dan Kebijakan Privasi terlebih dahulu.');

    setLoading(true);
    try {
      const { ok, data } = await postJson<ChallengeResponse & { error?: string }>(`/api/auth/${mode}`, isRegister
        ? { name: name.trim(), email: email.trim(), password }
        : { email: email.trim(), password });
      if (!ok) return setError(data.message ?? data.error ?? 'Permintaan gagal. Silakan coba lagi.');
      startChallenge(data, data.message);
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setLoading(false);
    }
  }

  async function loginDemo() {
    setError('');
    setNotice('');
    setLoading(true);
    try {
      const { ok, data } = await postJson('/api/auth/demo');
      if (!ok) return setError(data.message ?? 'Akun demo tidak tersedia.');
      setSignedIn(true);
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setLoading(false);
    }
  }

  function backToLogin() {
    setChallenge(null);
    setError('');
    setNotice('');
    if (isRegister) router.push('/login');
  }

  if (signedIn) {
    return (
      <AuthShell compactOnMobile>
        <div className="badge success" aria-hidden="true">{Icons.check}</div>
        <h2>Login berhasil</h2>
        <p className="lead" role="status">Sesi Anda tersimpan dengan aman.</p>
        <DeleteAccount />
      </AuthShell>
    );
  }

  if (challenge) {
    return (
      <AuthShell compactOnMobile>
        <VerifyCodeStep
          challenge={challenge}
          showSteps={isRegister}
          initialNotice={notice}
          onChallengeChange={setChallenge}
          onBack={backToLogin}
          onSignedIn={() => setSignedIn(true)}
        />
      </AuthShell>
    );
  }

  if (isRegister) {
    return (
      <AuthShell compactOnMobile>
        <Link className="back" href="/login">← Kembali ke halaman masuk</Link>
        <Steps current={1} />
        <h2>Daftar Akun Baru</h2>
        <p className="lead">Buat akun untuk mulai menjaga kesehatan motor Anda. Gunakan email aktif: kami kirim kode masuk ke sana.</p>
        <form onSubmit={submit} noValidate>
          <TextField label="Nama lengkap" icon={Icons.user} name="name" autoComplete="name" placeholder="Nama sesuai identitas" value={name} onChange={(event) => setName(event.target.value)} required />
          <TextField label="Email" icon={Icons.mail} name="email" type="email" autoComplete="email" placeholder="nama@email.com" value={email} onChange={(event) => setEmail(event.target.value)} required />
          <PasswordField
            label="Kata sandi"
            name="password"
            autoComplete="new-password"
            placeholder="Minimal 8 karakter"
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            required
            hint={<><PasswordMeter value={password} /><p className="hint">Minimal 8 karakter, disarankan kombinasi huruf dan angka</p></>}
          />
          <PasswordField label="Konfirmasi kata sandi" icon={Icons.shield} toggle={false} name="confirmPassword" autoComplete="new-password" placeholder="Ulangi kata sandi" value={confirmPassword} onChange={(event) => setConfirmPassword(event.target.value)} required />
          <label className="agree">
            <input type="checkbox" checked={agreed} onChange={(event) => setAgreed(event.target.checked)} />
            <span>Saya menyetujui <strong>Syarat &amp; Ketentuan</strong> dan <strong>Kebijakan Privasi</strong> yang berlaku.</span>
          </label>
          <FormMessage error={error} notice={notice} />
          <button className="btn primary" type="submit" disabled={loading}>{loading ? 'Mohon tunggu…' : 'Buat Akun'}</button>
        </form>
        <p className="alt">Sudah punya akun? <Link href="/login">Masuk di sini</Link></p>
      </AuthShell>
    );
  }

  return (
    <AuthShell>
      <h2>Masuk ke akun</h2>
      <p className="lead">Gunakan email dan kata sandi yang Anda daftarkan.</p>
      <form onSubmit={submit} noValidate>
        <TextField label="Email" icon={Icons.mail} name="email" type="email" autoComplete="email" placeholder="nama@email.com" value={email} onChange={(event) => setEmail(event.target.value)} required />
        <PasswordField label="Kata sandi" name="password" autoComplete="current-password" placeholder="Masukkan kata sandi" value={password} onChange={(event) => setPassword(event.target.value)} required />
        <div className="row-end">
          <Link href="/forgot-password">Lupa kata sandi?</Link>
        </div>
        <FormMessage error={error} notice={notice} />
        <button className="btn primary" type="submit" disabled={loading}>{loading ? 'Mohon tunggu…' : 'Masuk'}</button>
      </form>
      <div className="divider">belum punya akun?</div>
      <Link className="btn secondary" href="/register">Daftar Akun Baru</Link>
      <button className="demo" type="button" disabled={loading} onClick={loginDemo}>Masuk Cepat (Akun Demo)</button>
      <p className="foot">Dengan melanjutkan, Anda menyetujui <strong>Syarat &amp; Ketentuan</strong> dan <strong>Kebijakan Privasi</strong></p>
    </AuthShell>
  );
}

type VerifyCodeStepProps = {
  challenge: Challenge;
  showSteps: boolean;
  initialNotice: string;
  onChallengeChange: (challenge: Challenge) => void;
  onBack: () => void;
  onSignedIn: () => void;
};

function VerifyCodeStep({ challenge, showSteps, initialNotice, onChallengeChange, onBack, onSignedIn }: VerifyCodeStepProps) {
  const [code, setCode] = useState('');
  const [error, setError] = useState('');
  const [notice, setNotice] = useState(initialNotice);
  const [loading, setLoading] = useState(false);
  const [secondsLeft, setSecondsLeft] = useState(RESEND_SECONDS);

  useEffect(() => {
    if (secondsLeft <= 0) return;
    const timer = window.setTimeout(() => setSecondsLeft((value) => value - 1), 1000);
    return () => window.clearTimeout(timer);
  }, [secondsLeft]);

  async function verify(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError('');
    if (!/^\d{6}$/.test(code)) return setError('Masukkan 6 angka kode dari email.');
    setLoading(true);
    try {
      const { ok, data } = await postJson('/api/auth/verify-code', { challengeId: challenge.challengeId, code });
      if (!ok) return setError(data.message ?? 'Kode salah atau sudah kedaluwarsa.');
      onSignedIn();
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setLoading(false);
    }
  }

  async function resend() {
    setError('');
    setNotice('');
    setLoading(true);
    try {
      const { ok, data } = await postJson<ChallengeResponse>('/api/auth/resend-code', { challengeId: challenge.challengeId });
      if (!ok || !data.challengeId) return setError(data.message ?? 'Kode belum dapat dikirim ulang.');
      onChallengeChange({ challengeId: data.challengeId, email: data.email ?? challenge.email });
      setCode('');
      setNotice('Kode baru sudah dikirim ke email Anda.');
      setSecondsLeft(RESEND_SECONDS);
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setLoading(false);
    }
  }

  return (
    <>
      <button className="back" type="button" onClick={onBack}>← Kembali ke halaman masuk</button>
      {showSteps && <Steps current={2} />}
      <div className="badge" aria-hidden="true">{Icons.mail}</div>
      <h2>Cek Email Anda</h2>
      <p className="lead">
        Kami mengirim kode 6 angka ke <strong>{challenge.email}</strong>. Kode berlaku 10 menit. Periksa juga folder Spam.
      </p>
      <form onSubmit={verify} noValidate>
        <CodeInput value={code} onChange={setCode} disabled={loading} autoFocus />
        <FormMessage error={error} notice={notice} />
        <button className="btn green" type="submit" disabled={loading}>{loading ? 'Mohon tunggu…' : 'Masuk'}</button>
      </form>
      <p className="timer">
        {secondsLeft > 0
          ? `Kirim ulang kode dalam ${secondsLeft} detik`
          : <button className="text-link" type="button" disabled={loading} onClick={resend}>Kirim ulang kode</button>}
      </p>
    </>
  );
}
