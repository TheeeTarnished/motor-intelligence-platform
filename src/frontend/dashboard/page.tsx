/**
 * Owner Dashboard
 * src/app/dashboard/page.tsx - Overview and quick actions
 */

'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import Link from 'next/link';
import { LogOut, Plus, AlertTriangle, Clock, CheckCircle, Bike } from 'lucide-react';

interface Motorcycle {
  id: string;
  brand: string;
  model: string;
  currentOdometer: number;
}

interface DashboardData {
  motorcycles: {
    total: number;
    list: Motorcycle[];
  };
  schedulesSummary: {
    overdue: number;
    due: number;
    upcoming: number;
  };
  recentMaintenanceRecords: any[];
}

export default function DashboardPage() {
  const router = useRouter();
  const [user, setUser] = useState<any>(null);
  const [dashboard, setDashboard] = useState<DashboardData | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    // Get user from session
    const userData = sessionStorage.getItem('user');
    if (!userData) {
      router.push('/login');
      return;
    }

    const parsedUser = JSON.parse(userData);
    setUser(parsedUser);

    // Fetch dashboard data
    loadDashboard();
  }, [router]);

  async function loadDashboard() {
    try {
      const response = await fetch('/api/v1/dashboard', {
        headers: {
          'x-user-id': sessionStorage.getItem('user')
            ? JSON.parse(sessionStorage.getItem('user')!).id
            : '',
        },
      });

      if (!response.ok) throw new Error('Failed to load dashboard');
      const data = await response.json();
      setDashboard(data.data);
    } catch (err) {
      setError('Gagal memuat dashboard');
    } finally {
      setLoading(false);
    }
  }

  async function handleLogout() {
    await fetch('/api/v1/auth/logout', { method: 'POST' });
    sessionStorage.removeItem('user');
    sessionStorage.removeItem('userRole');
    router.push('/login');
  }

  if (loading) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center">
        <div className="text-center">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto mb-4"></div>
          <p className="text-gray-600">Loading dashboard...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-gray-50">
      {/* Header */}
      <header className="bg-white shadow sticky top-0 z-40">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4 flex justify-between items-center">
          <div>
            <h1 className="text-2xl font-bold text-slate-900">Motor Intelligence</h1>
            <p className="text-sm text-gray-600">Welcome, {user?.name}</p>
          </div>
          <button
            onClick={handleLogout}
            className="flex items-center gap-2 px-4 py-2 text-red-600 hover:bg-red-50 rounded-lg transition"
          >
            <LogOut className="w-5 h-5" />
            <span className="hidden sm:inline">Logout</span>
          </button>
        </div>
      </header>

      <main className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {error && (
          <div className="mb-6 p-4 bg-red-50 border border-red-200 text-red-700 rounded-lg">
            {error}
          </div>
        )}

        {/* Quick Stats */}
        <div className="grid grid-cols-1 md:grid-cols-4 gap-4 mb-8">
          {/* Total Motorcycles */}
          <div className="bg-white rounded-lg shadow p-6">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-gray-600 text-sm">Kendaraan</p>
                <p className="text-3xl font-bold text-slate-900">
                  {dashboard?.motorcycles.total || 0}
                </p>
              </div>
              <div className="bg-blue-100 p-3 rounded-lg">
                <Bike className="w-6 h-6 text-blue-600" />
              </div>
            </div>
          </div>

          {/* Overdue Schedules */}
          <div className="bg-white rounded-lg shadow p-6">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-gray-600 text-sm">Terlambat</p>
                <p className="text-3xl font-bold text-red-600">
                  {dashboard?.schedulesSummary.overdue || 0}
                </p>
              </div>
              <div className="bg-red-100 p-3 rounded-lg">
                <AlertTriangle className="w-6 h-6 text-red-600" />
              </div>
            </div>
          </div>

          {/* Due Soon */}
          <div className="bg-white rounded-lg shadow p-6">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-gray-600 text-sm">Jatuh Tempo</p>
                <p className="text-3xl font-bold text-yellow-600">
                  {dashboard?.schedulesSummary.due || 0}
                </p>
              </div>
              <div className="bg-yellow-100 p-3 rounded-lg">
                <Clock className="w-6 h-6 text-yellow-600" />
              </div>
            </div>
          </div>

          {/* Upcoming */}
          <div className="bg-white rounded-lg shadow p-6">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-gray-600 text-sm">Akan Datang</p>
                <p className="text-3xl font-bold text-green-600">
                  {dashboard?.schedulesSummary.upcoming || 0}
                </p>
              </div>
              <div className="bg-green-100 p-3 rounded-lg">
                <CheckCircle className="w-6 h-6 text-green-600" />
              </div>
            </div>
          </div>
        </div>

        {/* Motorcycles Section */}
        <div className="bg-white rounded-lg shadow p-6 mb-8">
          <div className="flex justify-between items-center mb-6">
            <h2 className="text-xl font-bold text-slate-900">Kendaraan Saya</h2>
            <Link
              href="/garage/add"
              className="flex items-center gap-2 bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-lg transition"
            >
              <Plus className="w-5 h-5" />
              <span className="hidden sm:inline">Tambah Kendaraan</span>
            </Link>
          </div>

          {dashboard && dashboard.motorcycles.list.length > 0 ? (
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
              {dashboard.motorcycles.list.map((moto) => (
                <Link
                  key={moto.id}
                  href={`/garage/${moto.id}`}
                  className="border border-gray-200 rounded-lg p-4 hover:shadow-lg transition"
                >
                  <div className="flex justify-between items-start mb-3">
                    <div>
                      <h3 className="font-bold text-slate-900">
                        {moto.brand} {moto.model}
                      </h3>
                      <p className="text-sm text-gray-600">Odometer</p>
                    </div>
                    <Bike className="w-5 h-5 text-blue-600" />
                  </div>
                  <p className="text-lg font-semibold text-blue-600">
                    {moto.currentOdometer.toLocaleString('id-ID')} km
                  </p>
                  <p className="text-xs text-gray-500 mt-2">
                    Klik untuk melihat detail →
                  </p>
                </Link>
              ))}
            </div>
          ) : (
            <div className="text-center py-8">
              <Bike className="w-12 h-12 text-gray-300 mx-auto mb-3" />
              <p className="text-gray-600 mb-4">Belum ada kendaraan</p>
              <Link
                href="/garage/add"
                className="inline-flex items-center gap-2 bg-blue-600 hover:bg-blue-700 text-white px-6 py-2 rounded-lg transition"
              >
                <Plus className="w-5 h-5" />
                Tambah Kendaraan Pertama
              </Link>
            </div>
          )}
        </div>

        {/* Quick Actions */}
        <div className="bg-white rounded-lg shadow p-6">
          <h2 className="text-xl font-bold text-slate-900 mb-4">Tindakan Cepat</h2>
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
            <Link
              href="/garage"
              className="p-4 bg-blue-50 hover:bg-blue-100 text-blue-700 rounded-lg text-center font-medium transition"
            >
              📊 Garasi
            </Link>
            <Link
              href="/garage"
              className="p-4 bg-yellow-50 hover:bg-yellow-100 text-yellow-700 rounded-lg text-center font-medium transition"
            >
              🔧 Perawatan
            </Link>
            <Link
              href="/garage"
              className="p-4 bg-purple-50 hover:bg-purple-100 text-purple-700 rounded-lg text-center font-medium transition"
            >
              🔍 Inspeksi
            </Link>
            <Link
              href="/garage"
              className="p-4 bg-green-50 hover:bg-green-100 text-green-700 rounded-lg text-center font-medium transition"
            >
              📅 Jadwal
            </Link>
          </div>
        </div>
      </main>
    </div>
  );
}
