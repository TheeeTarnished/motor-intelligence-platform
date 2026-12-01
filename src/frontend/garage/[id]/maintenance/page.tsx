'use client';

import { useState } from 'react';
import { useRouter, useParams } from 'next/navigation';
import { ArrowLeft, Plus, Trash2 } from 'lucide-react';

interface MaintenanceItem {
  id: string;
  itemName: string;
  action: string;
  notes: string;
}

export default function MaintenancePage() {
  const router = useRouter();
  const params = useParams();
  const id = params.id as string;

  const [formData, setFormData] = useState({
    performedAt: new Date().toISOString().split('T')[0],
    odometerValue: '',
    workshopName: '',
    cost: '',
    notes: '',
  });

  const [items, setItems] = useState<MaintenanceItem[]>([]);
  const [newItem, setNewItem] = useState({
    itemName: '',
    action: '',
    notes: '',
  });

  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  function addItem() {
    if (!newItem.itemName.trim() || !newItem.action.trim()) {
      setError('Nama dan aksi item tidak boleh kosong');
      return;
    }

    setItems([
      ...items,
      {
        id: Date.now().toString(),
        ...newItem,
      },
    ]);

    setNewItem({ itemName: '', action: '', notes: '' });
    setError('');
  }

  function removeItem(id: string) {
    setItems(items.filter((item) => item.id !== id));
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    setError('');

    if (items.length === 0) {
      setError('Tambahkan minimal 1 item perawatan');
      return;
    }

    if (!formData.performedAt) {
      setError('Tanggal perawatan tidak boleh kosong');
      return;
    }

    setLoading(true);

    try {
      const response = await fetch(`/api/motorcycles/${id}/maintenance`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          performedAt: new Date(formData.performedAt).toISOString(),
          odometerValue: formData.odometerValue
            ? parseInt(formData.odometerValue)
            : null,
          workshopName: formData.workshopName || null,
          cost: formData.cost ? parseFloat(formData.cost) : null,
          notes: formData.notes || null,
          items: items.map((item) => ({
            itemName: item.itemName,
            action: item.action,
            notes: item.notes || null,
          })),
        }),
      });

      if (!response.ok) {
        const data = await response.json();
        setError(data.error || 'Gagal menyimpan perawatan');
        return;
      }

      router.push(`/garage/${id}`);
    } catch (err) {
      setError('Terjadi kesalahan saat menyimpan');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="min-h-screen bg-gray-50">
      {/* Header */}
      <header className="bg-white shadow sticky top-0 z-40">
        <div className="max-w-2xl mx-auto px-4 py-4 flex items-center gap-3">
          <button
            onClick={() => router.back()}
            className="p-2 hover:bg-gray-100 rounded-lg transition"
          >
            <ArrowLeft className="w-5 h-5" />
          </button>
          <h1 className="text-2xl font-bold">Catat Perawatan</h1>
        </div>
      </header>

      <main className="max-w-2xl mx-auto px-4 py-6">
        <div className="bg-white rounded-lg shadow-md p-6">
          {error && (
            <div className="bg-red-50 border border-red-200 text-red-700 px-4 py-3 rounded mb-6 text-sm">
              {error}
            </div>
          )}

          <form onSubmit={handleSubmit} className="space-y-6">
            {/* Tanggal Perawatan */}
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">
                Tanggal Perawatan *
              </label>
              <input
                type="date"
                value={formData.performedAt}
                onChange={(e) =>
                  setFormData({ ...formData, performedAt: e.target.value })
                }
                className="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-transparent"
                required
                disabled={loading}
              />
            </div>

            {/* Odometer saat perawatan */}
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">
                Odometer saat perawatan (km)
              </label>
              <input
                type="number"
                value={formData.odometerValue}
                onChange={(e) =>
                  setFormData({ ...formData, odometerValue: e.target.value })
                }
                min="0"
                placeholder="Opsional"
                className="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-transparent"
                disabled={loading}
              />
            </div>

            {/* Nama Bengkel */}
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">
                Bengkel / Lokasi perawatan
              </label>
              <input
                type="text"
                value={formData.workshopName}
                onChange={(e) =>
                  setFormData({ ...formData, workshopName: e.target.value })
                }
                placeholder="Contoh: Bengkel Jaya, Service Center Honda"
                className="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-transparent"
                disabled={loading}
              />
            </div>

            {/* Biaya */}
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">
                Biaya perawatan (Rp)
              </label>
              <input
                type="number"
                value={formData.cost}
                onChange={(e) =>
                  setFormData({ ...formData, cost: e.target.value })
                }
                min="0"
                placeholder="Opsional"
                className="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-transparent"
                disabled={loading}
              />
            </div>

            {/* Catatan Umum */}
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">
                Catatan perawatan
              </label>
              <textarea
                value={formData.notes}
                onChange={(e) =>
                  setFormData({ ...formData, notes: e.target.value })
                }
                placeholder="Catatan tambahan atau saran teknisi"
                rows={3}
                className="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500 focus:border-transparent resize-none"
                disabled={loading}
              />
            </div>

            {/* Item Perawatan */}
            <div className="bg-blue-50 rounded-lg p-4">
              <h3 className="font-bold mb-4 text-sm">Item Perawatan *</h3>

              {items.length > 0 && (
                <div className="space-y-2 mb-4">
                  {items.map((item) => (
                    <div
                      key={item.id}
                      className="bg-white p-3 rounded-lg border border-gray-200 flex justify-between items-start"
                    >
                      <div className="flex-1">
                        <p className="font-medium text-sm">{item.itemName}</p>
                        <p className="text-xs text-gray-600">{item.action}</p>
                        {item.notes && (
                          <p className="text-xs text-gray-500 mt-1">{item.notes}</p>
                        )}
                      </div>
                      <button
                        type="button"
                        onClick={() => removeItem(item.id)}
                        className="p-1 hover:bg-red-50 rounded transition ml-2"
                      >
                        <Trash2 className="w-4 h-4 text-red-600" />
                      </button>
                    </div>
                  ))}
                </div>
              )}

              <div className="space-y-3">
                <input
                  type="text"
                  value={newItem.itemName}
                  onChange={(e) =>
                    setNewItem({ ...newItem, itemName: e.target.value })
                  }
                  placeholder="Nama item (contoh: Oli Mesin)"
                  className="w-full px-3 py-2 border border-gray-300 rounded text-sm focus:ring-2 focus:ring-blue-500 focus:border-transparent"
                  disabled={loading}
                />
                <input
                  type="text"
                  value={newItem.action}
                  onChange={(e) =>
                    setNewItem({ ...newItem, action: e.target.value })
                  }
                  placeholder="Aksi (contoh: Diganti)"
                  className="w-full px-3 py-2 border border-gray-300 rounded text-sm focus:ring-2 focus:ring-blue-500 focus:border-transparent"
                  disabled={loading}
                />
                <input
                  type="text"
                  value={newItem.notes}
                  onChange={(e) =>
                    setNewItem({ ...newItem, notes: e.target.value })
                  }
                  placeholder="Catatan item (opsional)"
                  className="w-full px-3 py-2 border border-gray-300 rounded text-sm focus:ring-2 focus:ring-blue-500 focus:border-transparent"
                  disabled={loading}
                />
                <button
                  type="button"
                  onClick={addItem}
                  className="w-full py-2 bg-blue-600 hover:bg-blue-700 text-white rounded text-sm font-medium transition flex items-center justify-center gap-2"
                  disabled={loading}
                >
                  <Plus className="w-4 h-4" />
                  Tambah Item
                </button>
              </div>
            </div>

            {/* Submit */}
            <div className="flex gap-3">
              <button
                type="button"
                onClick={() => router.back()}
                className="flex-1 px-4 py-3 border border-gray-300 rounded-lg hover:bg-gray-50 transition font-medium"
                disabled={loading}
              >
                Batal
              </button>
              <button
                type="submit"
                className="flex-1 px-4 py-3 bg-blue-600 hover:bg-blue-700 text-white rounded-lg transition font-medium disabled:opacity-50"
                disabled={loading}
              >
                {loading ? 'Menyimpan...' : 'Simpan Perawatan'}
              </button>
            </div>
          </form>
        </div>
      </main>
    </div>
  );
}
