/**
 * Garage Page
 * src/app/garage/page.tsx - List and manage motorcycles
 */

'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import Link from 'next/link';
import { Plus, Edit2, Trash2, ArrowLeft, Bike } from 'lucide-react';

interface Motorcycle {
  id: string;
  brand: string;
  model: string;
  productionYear: number;
  licensePlate: string | null;
  currentOdometer: number;
}

export default function GaragePage() {
  const router = useRouter();
  const [motorcycles, setMotorcycles] = useState<Motorcycle[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [deleteId, setDeleteId] = useState<string | null>(null);
  const [deleting, setDeleting] = useState(false);

  useEffect(() => {
    const userData = sessionStorage.getItem('user');
    if (!userData) {
      router.push('/login');
      return;
    }
    loadMotorcycles();
  }, [router]);

  async function loadMotorcycles() {
    try {
      const userId = JSON.parse(sessionStorage.getItem('user')!).id;
      const response = await fetch('/api/v1/motorcycles', {
        headers: { 'x-user-id': userId },
      });

      if (!response.ok) throw new Error('Failed to load motorcycles');
      const data = await response.json();
      setMotorcycles(data.data || []);
    } catch (err) {
      setError('Gagal memuat data kendaraan');
    } finally {
      setLoading(false);
    }
  }

  async function handleDelete() {
    if (!deleteId) return;
    setDeleting(true);

    try {
      const userId = JSON.parse(sessionStorage.getItem('user')!).id;
      const response = await fetch(`/api/v1/motorcycles/${deleteId}`, {
        method: 'DELETE',
        headers: { 'x-user-id': userId },
      });

      if (!response.ok) throw new Error('Failed to delete');
      setMotorcycles(motorcycles.filter((m) => m.id !== deleteId));
      setDeleteId(null);
    } catch (err) {
      setError('Gagal menghapus kendaraan');
    } finally {
      setDeleting(false);
    }
  }

  if (loading) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center">
        <div className="text-center">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto mb-4"></div>
          <p className="text-gray-600">Loading garasi...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-gray-50">
      {/* Header */}
      <header className="bg-white shadow sticky top-0 z-40">
        <div className="max-w-6xl mx-auto px-4 py-4 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <button
              onClick={() => router.back()}
              className="p-2 hover:bg-gray-100 rounded-lg transition"
            >
              <ArrowLeft className="w-5 h-5" />
            </button>
            <h1 className="text-2xl font-bold text-slate-900">Garasi</h1>
          </div>
          <Link
            href="/garage/add"
            className="flex items-center gap-2 bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg transition"
          >
            <Plus className="w-5 h-5" />
            <span className="hidden sm:inline">Tambah</span>
          </Link>
        </div>
      </header>

      <main className="max-w-6xl mx-auto px-4 py-8">
        {error && (
          <div className="mb-6 p-4 bg-red-50 border border-red-200 text-red-700 rounded-lg">
            {error}
          </div>
        )}

        {motorcycles.length === 0 ? (
          <div className="text-center py-12">
            <Bike className="w-16 h-16 text-gray-300 mx-auto mb-4" />
            <p className="text-gray-600 mb-6">Belum ada kendaraan</p>
            <Link
              href="/garage/add"
              className="inline-flex items-center gap-2 bg-blue-600 hover:bg-blue-700 text-white px-6 py-3 rounded-lg transition"
            >
              <Plus className="w-5 h-5" />
              Tambah Kendaraan
            </Link>
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            {motorcycles.map((moto) => (
              <div
                key={moto.id}
                className="bg-white rounded-lg shadow-md hover:shadow-lg transition overflow-hidden"
              >
                <div className="p-6">
                  {/* Header */}
                  <div className="flex justify-between items-start mb-4">
                    <div>
                      <h2 className="text-xl font-bold text-slate-900">
                        {moto.brand} {moto.model}
                      </h2>
                      <p className="text-sm text-gray-600">{moto.productionYear}</p>
                    </div>
                    <Bike className="w-6 h-6 text-blue-600" />
                  </div>

                  {/* Details */}
                  <div className="space-y-2 mb-4 py-4 border-y border-gray-200">
                    {moto.licensePlate && (
                      <p className="text-sm">
                        <span className="font-medium text-gray-700">Plat:</span>{' '}
                        <span className="text-gray-600">{moto.licensePlate}</span>
                      </p>
                    )}
                    <p className="text-sm">
                      <span className="font-medium text-gray-700">Odometer:</span>{' '}
                      <span className="text-lg font-semibold text-blue-600">
                        {moto.currentOdometer.toLocaleString('id-ID')} km
                      </span>
                    </p>
                  </div>

                  {/* Actions */}
                  <div className="flex gap-2">
                    <Link
                      href={`/garage/${moto.id}`}
                      className="flex-1 bg-blue-50 hover:bg-blue-100 text-blue-700 font-medium py-2 rounded-lg transition text-center"
                    >
                      Detail
                    </Link>
                    <Link
                      href={`/garage/${moto.id}/edit`}
                      className="flex items-center justify-center gap-2 px-3 py-2 border border-gray-300 hover:bg-gray-50 rounded-lg transition"
                      title="Edit"
                    >
                      <Edit2 className="w-4 h-4 text-blue-600" />
                    </Link>
                    <button
                      onClick={() => setDeleteId(moto.id)}
                      className="flex items-center justify-center gap-2 px-3 py-2 border border-gray-300 hover:bg-red-50 rounded-lg transition"
                      title="Hapus"
                    >
                      <Trash2 className="w-4 h-4 text-red-600" />
                    </button>
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}
      </main>

      {/* Delete Modal */}
      {deleteId && (
        <div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center p-4 z-50">
          <div className="bg-white rounded-lg p-6 max-w-sm w-full">
            <h3 className="text-lg font-bold mb-4">Hapus Kendaraan?</h3>
            <p className="text-gray-600 mb-6">
              Tindakan ini akan menghapus kendaraan dan semua data terkait. Ini tidak dapat
              dibatalkan.
            </p>
            <div className="flex gap-3">
              <button
                onClick={() => setDeleteId(null)}
                className="flex-1 px-4 py-2 border border-gray-300 rounded-lg hover:bg-gray-50 transition font-medium"
                disabled={deleting}
              >
                Batal
              </button>
              <button
                onClick={handleDelete}
                className="flex-1 px-4 py-2 bg-red-600 hover:bg-red-700 text-white rounded-lg transition font-medium disabled:opacity-50"
                disabled={deleting}
              >
                {deleting ? 'Menghapus...' : 'Hapus'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
