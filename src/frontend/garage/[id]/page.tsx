/**
 * Motorcycle Detail Page
 * src/app/garage/[id]/page.tsx - View motorcycle with multiple tabs
 */

'use client';

import { useEffect, useState } from 'react';
import { useRouter, useParams } from 'next/navigation';
import Link from 'next/link';
import { ArrowLeft, Edit2 } from 'lucide-react';

interface Motorcycle {
  id: string;
  brand: string;
  model: string;
  productionYear: number;
  licensePlate: string | null;
  currentOdometer: number;
}

export default function MotorcycleDetailPage() {
  const router = useRouter();
  const params = useParams();
  const id = params.id as string;

  const [motorcycle, setMotorcycle] = useState<Motorcycle | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [activeTab, setActiveTab] = useState('overview');

  const tabs = [
    { id: 'overview', label: 'Ringkasan' },
    { id: 'odometer', label: 'Odometer' },
    { id: 'maintenance', label: 'Perawatan' },
    { id: 'inspection', label: 'Inspeksi' },
    { id: 'schedule', label: 'Jadwal' },
  ];

  useEffect(() => {
    const userData = sessionStorage.getItem('user');
    if (!userData) {
      router.push('/login');
      return;
    }

    loadMotorcycle();
  }, [id, router]);

  async function loadMotorcycle() {
    try {
      const userId = JSON.parse(sessionStorage.getItem('user')!).id;
      const response = await fetch(`/api/v1/motorcycles/${id}`, {
        headers: { 'x-user-id': userId },
      });

      if (!response.ok) throw new Error('Failed to load motorcycle');
      const data = await response.json();
      setMotorcycle(data.data);
    } catch (err) {
      setError('Gagal memuat data kendaraan');
    } finally {
      setLoading(false);
    }
  }

  if (loading) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center">
        <div className="text-center">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto mb-4"></div>
          <p className="text-gray-600">Loading...</p>
        </div>
      </div>
    );
  }

  if (error || !motorcycle) {
    return (
      <div className="min-h-screen bg-gray-50">
        <header className="bg-white shadow">
          <div className="max-w-4xl mx-auto px-4 py-4 flex items-center gap-3">
            <button
              onClick={() => router.back()}
              className="p-2 hover:bg-gray-100 rounded-lg transition"
            >
              <ArrowLeft className="w-5 h-5" />
            </button>
          </div>
        </header>
        <main className="max-w-4xl mx-auto px-4 py-6 text-center">
          <p className="text-red-600">{error || 'Kendaraan tidak ditemukan'}</p>
        </main>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-gray-50">
      {/* Header */}
      <header className="bg-white shadow sticky top-0 z-40">
        <div className="max-w-4xl mx-auto px-4 py-4 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <button
              onClick={() => router.back()}
              className="p-2 hover:bg-gray-100 rounded-lg transition"
            >
              <ArrowLeft className="w-5 h-5" />
            </button>
            <div>
              <h1 className="text-2xl font-bold text-slate-900">
                {motorcycle.brand} {motorcycle.model}
              </h1>
              <p className="text-sm text-gray-600">{motorcycle.productionYear}</p>
            </div>
          </div>
          <Link
            href={`/garage/${id}/edit`}
            className="flex items-center gap-2 bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg transition"
          >
            <Edit2 className="w-5 h-5" />
            <span className="hidden sm:inline">Edit</span>
          </Link>
        </div>
      </header>

      {/* Tabs */}
      <div className="bg-white border-b sticky top-16 z-30">
        <div className="max-w-4xl mx-auto">
          <div className="overflow-x-auto">
            <div className="flex">
              {tabs.map((tab) => (
                <button
                  key={tab.id}
                  onClick={() => setActiveTab(tab.id)}
                  className={`px-4 py-3 sm:px-6 font-medium text-sm whitespace-nowrap transition ${
                    activeTab === tab.id
                      ? 'text-blue-600 border-b-2 border-blue-600'
                      : 'text-gray-600 hover:text-gray-900'
                  }`}
                >
                  {tab.label}
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>

      <main className="max-w-4xl mx-auto px-4 py-6">
        {/* Overview Tab */}
        {activeTab === 'overview' && (
          <div className="bg-white rounded-lg shadow-md p-6 space-y-6">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              {motorcycle.licensePlate && (
                <div className="p-4 bg-blue-50 rounded-lg">
                  <p className="text-sm text-gray-600 mb-1">Plat Nomor</p>
                  <p className="text-lg font-bold text-slate-900">{motorcycle.licensePlate}</p>
                </div>
              )}
              <div className="p-4 bg-green-50 rounded-lg">
                <p className="text-sm text-gray-600 mb-1">Odometer Saat Ini</p>
                <p className="text-lg font-bold text-green-600">
                  {motorcycle.currentOdometer.toLocaleString('id-ID')} km
                </p>
              </div>
            </div>

            <div>
              <h3 className="font-bold mb-4 text-slate-900">Tindakan Cepat</h3>
              <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
                <Link
                  href={`/garage/${id}/odometer`}
                  className="p-4 bg-blue-50 hover:bg-blue-100 text-blue-700 rounded-lg text-center font-medium transition text-sm"
                >
                  📊 Odometer
                </Link>
                <Link
                  href={`/garage/${id}/maintenance`}
                  className="p-4 bg-yellow-50 hover:bg-yellow-100 text-yellow-700 rounded-lg text-center font-medium transition text-sm"
                >
                  🔧 Perawatan
                </Link>
                <Link
                  href={`/garage/${id}/inspection`}
                  className="p-4 bg-purple-50 hover:bg-purple-100 text-purple-700 rounded-lg text-center font-medium transition text-sm"
                >
                  🔍 Inspeksi
                </Link>
                <Link
                  href={`/garage/${id}/schedule`}
                  className="p-4 bg-green-50 hover:bg-green-100 text-green-700 rounded-lg text-center font-medium transition text-sm"
                >
                  📅 Jadwal
                </Link>
              </div>
            </div>
          </div>
        )}

        {/* Odometer Tab */}
        {activeTab === 'odometer' && (
          <div className="bg-white rounded-lg shadow-md p-6">
            <div className="flex items-center justify-between mb-4">
              <h2 className="text-lg font-bold text-slate-900">Riwayat Odometer</h2>
              <Link
                href={`/garage/${id}/odometer`}
                className="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg text-sm transition"
              >
                + Catat
              </Link>
            </div>
            <p className="text-gray-600 text-sm">Belum ada riwayat odometer</p>
          </div>
        )}

        {/* Maintenance Tab */}
        {activeTab === 'maintenance' && (
          <div className="bg-white rounded-lg shadow-md p-6">
            <div className="flex items-center justify-between mb-4">
              <h2 className="text-lg font-bold text-slate-900">Riwayat Perawatan</h2>
              <Link
                href={`/garage/${id}/maintenance`}
                className="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg text-sm transition"
              >
                + Tambah
              </Link>
            </div>
            <p className="text-gray-600 text-sm">Belum ada riwayat perawatan</p>
          </div>
        )}

        {/* Inspection Tab */}
        {activeTab === 'inspection' && (
          <div className="bg-white rounded-lg shadow-md p-6">
            <div className="flex items-center justify-between mb-4">
              <h2 className="text-lg font-bold text-slate-900">Riwayat Inspeksi</h2>
              <Link
                href={`/garage/${id}/inspection`}
                className="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg text-sm transition"
              >
                + Catat
              </Link>
            </div>
            <p className="text-gray-600 text-sm">Belum ada riwayat inspeksi</p>
          </div>
        )}

        {/* Schedule Tab */}
        {activeTab === 'schedule' && (
          <div className="bg-white rounded-lg shadow-md p-6">
            <h2 className="text-lg font-bold text-slate-900 mb-4">Jadwal Pemeliharaan</h2>
            <p className="text-gray-600 text-sm">Belum ada jadwal perawatan yang aktif</p>
          </div>
        )}
      </main>
    </div>
  );
}
