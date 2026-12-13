'use client';

import { FormEvent, useState } from 'react';
import Link from 'next/link';
import { FormMessage, Icons, NETWORK_ERROR, PasswordField, postJson } from './fields';

/** Shown after sign-in: a small "Hapus akun" link that opens a password + confirmation form. */
export function DeleteAccount() {
  const [open, setOpen] = useState(false);
  const [password, setPassword] = useState('');
  const [understood, setUnderstood] = useState(false);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);
  const [deleted, setDeleted] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!password) return setError('Masukkan kata sandi Anda.');
    if (!understood) return setError('Centang pernyataan bahwa data akan hilang permanen.');
    setError('');
    setLoading(true);
    try {
      const { ok, data } = await postJson('/api/auth/delete-account', { password });
      if (ok) setDeleted(true);
      else setError(data.message ?? 'Akun belum dapat dihapus.');
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setLoading(false);
    }
  }

  if (deleted) {
    return (
      <div className="danger-zone" role="status">
        <p><strong>Akun sudah dihapus.</strong> Semua data motor, riwayat, dan perjalanan ikut terhapus.</p>
        <Link className="btn secondary" href="/register">Daftar Akun Baru</Link>
      </div>
    );
  }

  if (!open) {
    return <button className="demo danger-link" type="button" onClick={() => setOpen(true)}>Hapus akun</button>;
  }

  return (
    <form className="danger-zone" onSubmit={submit} noValidate>
      <h3>Hapus akun</h3>
      <p className="hint">Akun dan semua data Anda (motor, riwayat servis, perjalanan, diagnosis, foto profil) dihapus permanen dan tidak bisa dikembalikan.</p>
      <PasswordField label="Kata sandi" icon={Icons.lock} name="password" autoComplete="current-password" placeholder="Masukkan kata sandi" value={password} onChange={(event) => setPassword(event.target.value)} required />
      <label className="agree">
        <input type="checkbox" checked={understood} onChange={(event) => setUnderstood(event.target.checked)} />
        <span>Saya paham data akan hilang permanen.</span>
      </label>
      <FormMessage error={error} />
      <button className="btn danger" type="submit" disabled={loading}>{loading ? 'Menghapus…' : 'Hapus Akun Permanen'}</button>
      <button className="demo" type="button" disabled={loading} onClick={() => { setOpen(false); setError(''); setPassword(''); setUnderstood(false); }}>Batal</button>
    </form>
  );
}
