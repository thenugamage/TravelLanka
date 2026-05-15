import { useState, useEffect } from 'react';
import {
  Plus, Edit2, Trash2, Search, ShieldCheck,
  Building2, Star, DollarSign, MapPin, Check,
  X, TrendingUp, Database, Activity, RefreshCw, Save,
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import { Hotel } from '../data/hotels';
import { fetchHotels as apiFetchHotels, updateHotelPrice, ApiHotel } from '../api/hotelApi';

type ModalMode = 'add' | 'edit' | null;

const emptyHotel: Omit<Hotel, 'id'> = {
  name: '', location: '', city: '', country: '',
  price: 100, rating: 4.0, reviewCount: 0,
  image: '', images: [], amenities: [],
  description: '', type: 'city', propertyType: 'hotel', featured: false,
};

const amenityOptions = ['WiFi', 'Pool', 'Spa', 'Restaurant', 'Bar', 'Gym', 'AC', 'Parking', 'Beach Access', 'Room Service', 'Concierge', 'Breakfast'];

const typeColors: Record<string, { color: string; bg: string }> = {
  luxury:   { color: '#7C3AED', bg: '#F5F3FF' },
  beach:    { color: '#0369A1', bg: '#EFF6FF' },
  city:     { color: '#047857', bg: '#ECFDF5' },
  mountain: { color: '#B45309', bg: '#FFFBEB' },
  budget:   { color: '#4B5563', bg: '#F9FAFB' },
};

// ── Price Management Tab ──────────────────────────────────────────────────────

function PriceManagement() {
  const [apiHotels, setApiHotels] = useState<ApiHotel[]>([]);
  const [loading, setLoading] = useState(true);
  const [fetchError, setFetchError] = useState<string | null>(null);
  const [editingId, setEditingId] = useState<string | null>(null);
  const [editPrice, setEditPrice] = useState('');
  const [saving, setSaving] = useState(false);
  const [notif, setNotif] = useState<{ type: 'success' | 'error'; msg: string } | null>(null);

  const showNotif = (type: 'success' | 'error', msg: string) => {
    setNotif({ type, msg });
    setTimeout(() => setNotif(null), 3500);
  };

  const load = () => {
    setLoading(true);
    setFetchError(null);
    apiFetchHotels()
      .then(data => { setApiHotels(data); setLoading(false); })
      .catch(err => { setFetchError(err instanceof Error ? err.message : 'Failed to fetch hotels'); setLoading(false); });
  };

  useEffect(() => { load(); }, []);

  const startEdit = (hotel: ApiHotel) => { setEditingId(hotel.id); setEditPrice(String(hotel.price)); };
  const cancelEdit = () => { setEditingId(null); setEditPrice(''); };

  const savePrice = async (hotel: ApiHotel) => {
    const price = parseFloat(editPrice);
    if (isNaN(price) || price <= 0) { showNotif('error', 'Enter a valid price greater than 0.'); return; }
    setSaving(true);
    try {
      const updated = await updateHotelPrice(hotel.id, price);
      setApiHotels(prev => prev.map(h => h.id === updated.id ? updated : h));
      cancelEdit();
      showNotif('success', `Price updated for "${hotel.name}".`);
    } catch (err) {
      showNotif('error', err instanceof Error ? err.message : 'Failed to update price.');
    } finally {
      setSaving(false);
    }
  };

  return (
    <div>
      {/* Notification */}
      {notif && (
        <div
          className="fixed top-20 right-4 z-50 flex items-center gap-2.5 px-4 py-3 rounded-xl shadow-xl text-sm font-semibold"
          style={notif.type === 'success' ? { backgroundColor: '#059669', color: 'white' } : { backgroundColor: '#EF4444', color: 'white' }}
        >
          {notif.type === 'success' ? <Check size={15} /> : <X size={15} />}
          {notif.msg}
        </div>
      )}

      {/* Section header */}
      <div className="flex items-center justify-between mb-4">
        <div>
          <h2 className="font-bold" style={{ color: '#1F2933' }}>Live Price Management</h2>
          <p style={{ color: '#9CA3AF', fontSize: '0.8rem' }}>
            Fetched from FastAPI · <span className="font-mono">GET /hotels</span> · saves via <span className="font-mono">PUT /hotels/{'{id}'}</span>
          </p>
        </div>
        <button
          onClick={load}
          disabled={loading}
          className="flex items-center gap-2 px-4 py-2.5 rounded-xl border border-gray-200 text-sm font-semibold hover:bg-gray-50 transition-colors disabled:opacity-50"
          style={{ color: '#6B7280' }}
        >
          <RefreshCw size={14} className={loading ? 'animate-spin' : ''} />
          Refresh
        </button>
      </div>

      {/* Loading */}
      {loading && (
        <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-14 text-center">
          <RefreshCw size={24} className="animate-spin mx-auto mb-3" style={{ color: '#0F4C5C' }} />
          <p style={{ color: '#9CA3AF', fontSize: '0.875rem' }}>Fetching hotels from API...</p>
        </div>
      )}

      {/* Error */}
      {!loading && fetchError && (
        <div className="bg-white rounded-2xl border border-red-100 shadow-sm p-10 text-center">
          <div className="w-12 h-12 rounded-xl bg-red-50 flex items-center justify-center mx-auto mb-4">
            <X size={20} className="text-red-400" />
          </div>
          <p className="font-semibold mb-1" style={{ color: '#1F2933' }}>Unable to reach API</p>
          <p className="mb-4" style={{ color: '#9CA3AF', fontSize: '0.8rem' }}>{fetchError}</p>
          <button
            onClick={load}
            className="px-5 py-2.5 rounded-xl text-white text-sm font-semibold hover:opacity-90 transition-all"
            style={{ backgroundColor: '#0F4C5C' }}
          >
            Retry
          </button>
        </div>
      )}

      {/* Table */}
      {!loading && !fetchError && (
        <div className="bg-white rounded-2xl border border-gray-100 shadow-sm overflow-hidden">
          <div className="px-5 py-3.5 border-b border-gray-100">
            <span style={{ color: '#6B7280', fontSize: '0.875rem' }}>
              <span className="font-semibold" style={{ color: '#1F2933' }}>{apiHotels.length}</span> hotels from API
            </span>
          </div>

          {/* Desktop */}
          <div className="overflow-x-auto hidden md:block">
            <table className="w-full">
              <thead>
                <tr style={{ backgroundColor: '#F9FAFB', borderBottom: '1px solid #F1F5F9' }}>
                  {['Hotel', 'Location', 'Type', 'Current Price / Night', 'Rating', 'Actions'].map(col => (
                    <th key={col} className="px-5 py-3.5 text-left text-xs font-bold uppercase tracking-wider" style={{ color: '#9CA3AF' }}>
                      {col}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {apiHotels.map((hotel, idx) => {
                  const isEditing = editingId === hotel.id;
                  const tc = typeColors[hotel.type ?? ''] ?? { color: '#4B5563', bg: '#F9FAFB' };
                  return (
                    <tr
                      key={hotel.id}
                      className="hover:bg-gray-50/70 transition-colors"
                      style={{ borderBottom: idx < apiHotels.length - 1 ? '1px solid #F9FAFB' : 'none' }}
                    >
                      {/* Hotel */}
                      <td className="px-5 py-4">
                        <div className="flex items-center gap-3">
                          {hotel.image && (
                            <img src={hotel.image} alt={hotel.name} className="w-10 h-10 rounded-xl object-cover flex-shrink-0" />
                          )}
                          <div>
                            <p className="font-semibold" style={{ color: '#1F2933', fontSize: '0.875rem' }}>{hotel.name}</p>
                            <p className="font-mono" style={{ color: '#9CA3AF', fontSize: '0.75rem' }}>{hotel.id}</p>
                          </div>
                        </div>
                      </td>

                      {/* Location */}
                      <td className="px-5 py-4">
                        <div className="flex items-center gap-1.5" style={{ color: '#4B5563', fontSize: '0.875rem' }}>
                          <MapPin size={12} style={{ color: '#9CA3AF' }} />
                          {hotel.location ?? '—'}
                        </div>
                      </td>

                      {/* Type */}
                      <td className="px-5 py-4">
                        {hotel.type ? (
                          <span className="px-2.5 py-1 rounded-lg text-xs font-semibold capitalize" style={{ backgroundColor: tc.bg, color: tc.color }}>
                            {hotel.type}
                          </span>
                        ) : <span style={{ color: '#D1D5DB' }}>—</span>}
                      </td>

                      {/* Price (editable) */}
                      <td className="px-5 py-4">
                        {isEditing ? (
                          <div className="relative w-32">
                            <span className="absolute left-3 top-1/2 -translate-y-1/2 font-medium" style={{ color: '#9CA3AF', fontSize: '0.875rem' }}>$</span>
                            <input
                              type="number" min="1" step="0.01"
                              value={editPrice}
                              onChange={e => setEditPrice(e.target.value)}
                              onKeyDown={e => { if (e.key === 'Enter') savePrice(hotel); if (e.key === 'Escape') cancelEdit(); }}
                              className="w-full border-2 border-[#0F4C5C] rounded-xl pl-7 pr-3 py-2 text-sm font-bold outline-none focus:ring-2 focus:ring-[#0F4C5C]/20"
                              style={{ color: '#1F2933' }}
                              autoFocus
                            />
                          </div>
                        ) : (
                          <div>
                            <span className="font-bold" style={{ color: '#0F4C5C', fontSize: '0.9rem' }}>${hotel.price}</span>
                            <span style={{ color: '#9CA3AF', fontSize: '0.75rem' }}>/night</span>
                          </div>
                        )}
                      </td>

                      {/* Rating */}
                      <td className="px-5 py-4">
                        {hotel.rating != null ? (
                          <div className="flex items-center gap-1.5">
                            <Star size={12} className="fill-amber-400 text-amber-400" />
                            <span className="font-semibold" style={{ color: '#1F2933', fontSize: '0.875rem' }}>{hotel.rating}</span>
                          </div>
                        ) : <span style={{ color: '#D1D5DB' }}>—</span>}
                      </td>

                      {/* Actions */}
                      <td className="px-5 py-4">
                        {isEditing ? (
                          <div className="flex items-center gap-1.5">
                            <button
                              onClick={() => savePrice(hotel)}
                              disabled={saving}
                              className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-white text-xs font-semibold hover:opacity-90 transition-all disabled:opacity-50"
                              style={{ backgroundColor: '#059669' }}
                            >
                              <Save size={12} />
                              {saving ? 'Saving…' : 'Save'}
                            </button>
                            <button
                              onClick={cancelEdit}
                              disabled={saving}
                              className="px-3 py-1.5 rounded-lg border border-gray-200 text-xs font-semibold hover:bg-gray-50 transition-colors disabled:opacity-50"
                              style={{ color: '#6B7280' }}
                            >
                              Cancel
                            </button>
                          </div>
                        ) : (
                          <button
                            onClick={() => startEdit(hotel)}
                            className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg border border-gray-200 text-xs font-semibold hover:bg-blue-50 hover:border-blue-200 transition-colors group"
                            style={{ color: '#6B7280' }}
                          >
                            <Edit2 size={12} className="text-blue-400 group-hover:text-blue-600" />
                            Edit Price
                          </button>
                        )}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>

          {/* Mobile cards */}
          <div className="md:hidden divide-y divide-gray-50">
            {apiHotels.map(hotel => {
              const isEditing = editingId === hotel.id;
              return (
                <div key={hotel.id} className="p-4">
                  <div className="flex items-start gap-3">
                    {hotel.image && (
                      <img src={hotel.image} alt={hotel.name} className="w-14 h-14 rounded-xl object-cover flex-shrink-0" />
                    )}
                    <div className="flex-1 min-w-0">
                      <p className="font-semibold" style={{ color: '#1F2933', fontSize: '0.875rem' }}>{hotel.name}</p>
                      <p className="text-xs mb-3" style={{ color: '#6B7280' }}>{hotel.location ?? '—'}</p>
                      {isEditing ? (
                        <div className="flex items-center gap-2 flex-wrap">
                          <div className="relative">
                            <span className="absolute left-2.5 top-1/2 -translate-y-1/2 text-xs font-medium" style={{ color: '#9CA3AF' }}>$</span>
                            <input
                              type="number" min="1" step="0.01"
                              value={editPrice}
                              onChange={e => setEditPrice(e.target.value)}
                              className="border-2 border-[#0F4C5C] rounded-xl pl-6 pr-2 py-1.5 text-sm font-bold w-28 outline-none"
                              style={{ color: '#1F2933' }}
                              autoFocus
                            />
                          </div>
                          <button
                            onClick={() => savePrice(hotel)}
                            disabled={saving}
                            className="flex items-center gap-1 px-3 py-1.5 rounded-lg text-white text-xs font-semibold disabled:opacity-50"
                            style={{ backgroundColor: '#059669' }}
                          >
                            <Save size={11} />
                            {saving ? '…' : 'Save'}
                          </button>
                          <button
                            onClick={cancelEdit}
                            disabled={saving}
                            className="px-3 py-1.5 rounded-lg border border-gray-200 text-xs font-semibold"
                            style={{ color: '#6B7280' }}
                          >
                            Cancel
                          </button>
                        </div>
                      ) : (
                        <div className="flex items-center gap-3">
                          <span className="font-bold" style={{ color: '#0F4C5C', fontSize: '0.875rem' }}>${hotel.price}/night</span>
                          <button
                            onClick={() => startEdit(hotel)}
                            className="flex items-center gap-1 px-2.5 py-1 rounded-lg bg-blue-50 text-blue-500 text-xs font-semibold"
                          >
                            <Edit2 size={11} /> Edit
                          </button>
                        </div>
                      )}
                    </div>
                  </div>
                </div>
              );
            })}
          </div>

          {apiHotels.length === 0 && (
            <div className="text-center py-14">
              <Database size={28} className="mx-auto mb-3" style={{ color: '#D1D5DB' }} />
              <p className="font-medium" style={{ color: '#6B7280', fontSize: '0.875rem' }}>No hotels returned from API</p>
            </div>
          )}
        </div>
      )}
    </div>
  );
}

// ── Admin Page ────────────────────────────────────────────────────────────────

export function AdminPage() {
  const { hotels, addHotel, updateHotel, deleteHotel } = useApp();
  const [activeTab, setActiveTab] = useState<'hotels' | 'prices'>('hotels');
  const [search, setSearch] = useState('');
  const [modalMode, setModalMode] = useState<ModalMode>(null);
  const [editingHotel, setEditingHotel] = useState<Hotel | null>(null);
  const [formData, setFormData] = useState<Omit<Hotel, 'id'>>(emptyHotel);
  const [deleteConfirm, setDeleteConfirm] = useState<string | null>(null);
  const [notification, setNotification] = useState<{ type: 'success' | 'error'; msg: string } | null>(null);
  const [filterType, setFilterType] = useState('all');

  const showNotif = (type: 'success' | 'error', msg: string) => {
    setNotification({ type, msg });
    setTimeout(() => setNotification(null), 3500);
  };

  const openAddModal = () => { setFormData(emptyHotel); setEditingHotel(null); setModalMode('add'); };
  const openEditModal = (hotel: Hotel) => { setEditingHotel(hotel); setFormData({ ...hotel }); setModalMode('edit'); };
  const closeModal = () => { setModalMode(null); setEditingHotel(null); setFormData(emptyHotel); };

  const toggleAmenity = (a: string) => {
    setFormData(p => ({
      ...p,
      amenities: p.amenities.includes(a) ? p.amenities.filter(x => x !== a) : [...p.amenities, a],
    }));
  };

  const handleSave = () => {
    if (!formData.name.trim() || !formData.location.trim() || !formData.price) {
      showNotif('error', 'Name, location, and price are required.');
      return;
    }
    if (modalMode === 'add') {
      const newHotel: Hotel = { ...formData, id: 'h' + Date.now(), images: formData.image ? [formData.image] : [] };
      addHotel(newHotel);
      showNotif('success', `"${newHotel.name}" has been added.`);
    } else if (modalMode === 'edit' && editingHotel) {
      updateHotel({ ...formData, id: editingHotel.id });
      showNotif('success', `"${formData.name}" has been updated.`);
    }
    closeModal();
  };

  const handleDelete = (id: string) => {
    const hotel = hotels.find(h => h.id === id);
    deleteHotel(id);
    setDeleteConfirm(null);
    showNotif('success', `"${hotel?.name}" has been removed.`);
  };

  const filtered = hotels.filter(h => {
    const matchSearch = h.name.toLowerCase().includes(search.toLowerCase()) ||
      h.location.toLowerCase().includes(search.toLowerCase());
    const matchType = filterType === 'all' || h.type === filterType;
    return matchSearch && matchType;
  });

  const stats = [
    { label: 'Total Hotels',     value: hotels.length,
      sub: `${hotels.filter(h => h.featured).length} featured`,
      icon: Building2, color: '#0F4C5C', bg: '#E8F4F7' },
    { label: 'Avg. Rating',      value: (hotels.reduce((a, h) => a + h.rating, 0) / hotels.length).toFixed(1),
      sub: 'out of 5.0',
      icon: Star,      color: '#B45309', bg: '#FFFBEB' },
    { label: 'Avg. Price/Night', value: `$${Math.round(hotels.reduce((a, h) => a + h.price, 0) / hotels.length)}`,
      sub: 'USD per night',
      icon: DollarSign, color: '#047857', bg: '#ECFDF5' },
    { label: 'Total Reviews',    value: hotels.reduce((a, h) => a + h.reviewCount, 0).toLocaleString(),
      sub: 'across all properties',
      icon: TrendingUp, color: '#7C3AED', bg: '#F5F3FF' },
  ];

  const inputClass = "w-full border border-gray-200 rounded-xl px-3.5 py-2.5 text-sm outline-none hover:border-gray-300 focus:border-[#0F4C5C] focus:ring-2 focus:ring-[#0F4C5C]/10 transition-all";

  return (
    <div style={{ backgroundColor: '#F8FAFC', minHeight: '100vh' }}>
      {/* Notification */}
      {notification && (
        <div
          className="fixed top-20 right-4 z-50 flex items-center gap-2.5 px-4 py-3 rounded-xl shadow-xl text-sm font-semibold"
          style={notification.type === 'success'
            ? { backgroundColor: '#059669', color: 'white' }
            : { backgroundColor: '#EF4444', color: 'white' }
          }
        >
          {notification.type === 'success' ? <Check size={15} /> : <X size={15} />}
          {notification.msg}
        </div>
      )}

      {/* ── Admin Header ── */}
      <div style={{ backgroundColor: '#0F4C5C' }} className="px-4 sm:px-6 pt-8">
        <div className="max-w-7xl mx-auto">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 pb-6">
            <div className="flex items-center gap-3.5">
              <div className="w-11 h-11 rounded-xl flex items-center justify-center flex-shrink-0" style={{ backgroundColor: '#FF8C42' }}>
                <ShieldCheck size={20} className="text-white" />
              </div>
              <div>
                <h1 className="text-white font-bold" style={{ fontSize: '1.375rem' }}>Admin Panel</h1>
                <p style={{ color: 'rgba(255,255,255,0.55)', fontSize: '0.875rem' }}>Hotel Management & API Data Provider</p>
              </div>
            </div>
            <div className="flex items-center gap-2">
              <span className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-medium" style={{ backgroundColor: 'rgba(255,255,255,0.1)', border: '1px solid rgba(255,255,255,0.15)', color: 'rgba(255,255,255,0.65)' }}>
                <Database size={11} /> {hotels.length} records
              </span>
              <span className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-medium" style={{ backgroundColor: 'rgba(74,222,128,0.15)', border: '1px solid rgba(74,222,128,0.3)', color: '#4ADE80' }}>
                <Activity size={11} /> API Online
              </span>
            </div>
          </div>

          {/* Tab switcher */}
          <div className="flex gap-1">
            {(['hotels', 'prices'] as const).map(tab => (
              <button
                key={tab}
                onClick={() => setActiveTab(tab)}
                className="px-5 py-3 text-sm font-semibold relative transition-colors"
                style={activeTab === tab ? { color: 'white' } : { color: 'rgba(255,255,255,0.5)' }}
              >
                {tab === 'hotels' ? 'Hotel Management' : 'Price Management'}
                {activeTab === tab && (
                  <span className="absolute bottom-0 left-0 right-0 h-0.5 rounded-t" style={{ backgroundColor: '#FF8C42' }} />
                )}
              </button>
            ))}
          </div>
        </div>
      </div>

      {/* ── Main Content ── */}
      <div className="max-w-7xl mx-auto px-4 sm:px-6 mt-6 pb-12">

        {/* ── Hotels Tab ── */}
        {activeTab === 'hotels' && (
          <>
            {/* Stats Cards */}
            <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
              {stats.map(stat => {
                const Icon = stat.icon;
                return (
                  <div key={stat.label} className="bg-white rounded-2xl border border-gray-100 shadow-sm p-5 hover:shadow-md transition-shadow">
                    <div className="flex items-center justify-between mb-3">
                      <div className="w-9 h-9 rounded-xl flex items-center justify-center" style={{ backgroundColor: stat.bg }}>
                        <Icon size={17} style={{ color: stat.color }} />
                      </div>
                    </div>
                    <p className="font-black mb-0.5" style={{ color: '#1F2933', fontSize: '1.5rem' }}>{stat.value}</p>
                    <p className="font-semibold" style={{ color: '#6B7280', fontSize: '0.8rem' }}>{stat.label}</p>
                    <p style={{ color: '#9CA3AF', fontSize: '0.75rem' }}>{stat.sub}</p>
                  </div>
                );
              })}
            </div>

            {/* Controls */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-4 mb-4">
              <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3">
                <div className="flex flex-col sm:flex-row items-start sm:items-center gap-3 flex-1 min-w-0">
                  {/* Search */}
                  <div className="flex items-center gap-2 border border-gray-200 rounded-xl px-3.5 py-2.5 hover:border-gray-300 focus-within:border-[#0F4C5C] transition-colors flex-1 max-w-xs">
                    <Search size={14} style={{ color: '#9CA3AF' }} />
                    <input
                      value={search}
                      onChange={e => setSearch(e.target.value)}
                      placeholder="Search hotels..."
                      className="flex-1 outline-none text-sm"
                      style={{ color: '#1F2933' }}
                    />
                    {search && (
                      <button onClick={() => setSearch('')}>
                        <X size={13} style={{ color: '#9CA3AF' }} />
                      </button>
                    )}
                  </div>

                  {/* Type filter chips */}
                  <div className="flex gap-1.5 flex-wrap">
                    {['all', 'luxury', 'beach', 'city', 'mountain', 'budget'].map(type => (
                      <button
                        key={type}
                        onClick={() => setFilterType(type)}
                        className="px-3 py-1.5 rounded-lg text-xs font-semibold border transition-all capitalize"
                        style={filterType === type
                          ? { backgroundColor: '#0F4C5C', color: 'white', borderColor: '#0F4C5C' }
                          : { backgroundColor: 'white', color: '#6B7280', borderColor: '#E5E7EB' }
                        }
                      >
                        {type === 'all' ? 'All' : type}
                      </button>
                    ))}
                  </div>
                </div>

                <button
                  onClick={openAddModal}
                  className="flex items-center gap-2 px-4 py-2.5 rounded-xl text-white text-sm font-semibold hover:opacity-90 transition-all active:scale-95 flex-shrink-0"
                  style={{ backgroundColor: '#FF8C42' }}
                >
                  <Plus size={15} />
                  Add Hotel
                </button>
              </div>
            </div>

            {/* Hotels Table */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm overflow-hidden">
              <div className="px-5 py-3.5 border-b border-gray-100 flex items-center justify-between">
                <span style={{ color: '#6B7280', fontSize: '0.875rem' }}>
                  <span className="font-semibold" style={{ color: '#1F2933' }}>{filtered.length}</span> of {hotels.length} hotels
                </span>
                <span className="text-xs px-2.5 py-1 rounded-full border border-gray-200 font-medium" style={{ color: '#9CA3AF' }}>
                  Demo Data
                </span>
              </div>

              {/* Desktop Table */}
              <div className="overflow-x-auto hidden md:block">
                <table className="w-full">
                  <thead>
                    <tr style={{ backgroundColor: '#F9FAFB', borderBottom: '1px solid #F1F5F9' }}>
                      {['Hotel', 'Location', 'Type', 'Price', 'Rating', 'Featured', 'Actions'].map(col => (
                        <th key={col} className="px-5 py-3.5 text-left text-xs font-bold uppercase tracking-wider" style={{ color: '#9CA3AF' }}>
                          {col}
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody>
                    {filtered.map((hotel, idx) => {
                      const tc = typeColors[hotel.type] || { color: '#4B5563', bg: '#F9FAFB' };
                      return (
                        <tr
                          key={hotel.id}
                          className="hover:bg-gray-50/70 transition-colors"
                          style={{ borderBottom: idx < filtered.length - 1 ? '1px solid #F9FAFB' : 'none' }}
                        >
                          <td className="px-5 py-4">
                            <div className="flex items-center gap-3">
                              <img src={hotel.image} alt={hotel.name} className="w-10 h-10 rounded-xl object-cover flex-shrink-0" />
                              <div>
                                <p className="font-semibold" style={{ color: '#1F2933', fontSize: '0.875rem' }}>{hotel.name}</p>
                                <p className="font-mono" style={{ color: '#9CA3AF', fontSize: '0.75rem' }}>{hotel.id}</p>
                              </div>
                            </div>
                          </td>
                          <td className="px-5 py-4">
                            <div className="flex items-center gap-1.5" style={{ color: '#4B5563', fontSize: '0.875rem' }}>
                              <MapPin size={12} style={{ color: '#9CA3AF' }} />
                              {hotel.location}
                            </div>
                          </td>
                          <td className="px-5 py-4">
                            <span
                              className="px-2.5 py-1 rounded-lg text-xs font-semibold capitalize"
                              style={{ backgroundColor: tc.bg, color: tc.color }}
                            >
                              {hotel.type}
                            </span>
                          </td>
                          <td className="px-5 py-4">
                            <span className="font-bold" style={{ color: '#0F4C5C', fontSize: '0.9rem' }}>${hotel.price}</span>
                            <span style={{ color: '#9CA3AF', fontSize: '0.75rem' }}>/night</span>
                          </td>
                          <td className="px-5 py-4">
                            <div className="flex items-center gap-1.5">
                              <Star size={12} className="fill-amber-400 text-amber-400" />
                              <span className="font-semibold" style={{ color: '#1F2933', fontSize: '0.875rem' }}>{hotel.rating}</span>
                            </div>
                          </td>
                          <td className="px-5 py-4">
                            {hotel.featured ? (
                              <span className="flex items-center gap-1 text-xs font-semibold" style={{ color: '#059669' }}>
                                <Check size={13} /> Yes
                              </span>
                            ) : (
                              <span style={{ color: '#D1D5DB', fontSize: '0.875rem' }}>—</span>
                            )}
                          </td>
                          <td className="px-5 py-4">
                            <div className="flex items-center gap-1.5">
                              <button
                                onClick={() => openEditModal(hotel)}
                                className="p-2 rounded-lg hover:bg-blue-50 transition-colors group"
                                title="Edit hotel"
                              >
                                <Edit2 size={14} className="text-blue-400 group-hover:text-blue-600" />
                              </button>
                              <button
                                onClick={() => setDeleteConfirm(hotel.id)}
                                className="p-2 rounded-lg hover:bg-red-50 transition-colors group"
                                title="Delete hotel"
                              >
                                <Trash2 size={14} className="text-red-300 group-hover:text-red-500" />
                              </button>
                            </div>
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>

              {/* Mobile Cards */}
              <div className="md:hidden divide-y divide-gray-50">
                {filtered.map(hotel => {
                  const tc = typeColors[hotel.type] || { color: '#4B5563', bg: '#F9FAFB' };
                  return (
                    <div key={hotel.id} className="p-4 hover:bg-gray-50/50 transition-colors">
                      <div className="flex items-start gap-3">
                        <img src={hotel.image} alt={hotel.name} className="w-14 h-14 rounded-xl object-cover flex-shrink-0" />
                        <div className="flex-1 min-w-0">
                          <div className="flex items-start justify-between gap-2">
                            <div>
                              <p className="font-semibold" style={{ color: '#1F2933', fontSize: '0.875rem' }}>{hotel.name}</p>
                              <p className="text-xs" style={{ color: '#6B7280' }}>{hotel.location}</p>
                            </div>
                            <div className="flex gap-1.5 flex-shrink-0">
                              <button onClick={() => openEditModal(hotel)} className="p-1.5 rounded-lg bg-blue-50 hover:bg-blue-100 transition-colors">
                                <Edit2 size={13} className="text-blue-500" />
                              </button>
                              <button onClick={() => setDeleteConfirm(hotel.id)} className="p-1.5 rounded-lg bg-red-50 hover:bg-red-100 transition-colors">
                                <Trash2 size={13} className="text-red-400" />
                              </button>
                            </div>
                          </div>
                          <div className="flex items-center flex-wrap gap-2 mt-2">
                            <span className="font-bold" style={{ color: '#0F4C5C', fontSize: '0.875rem' }}>${hotel.price}/night</span>
                            <div className="flex items-center gap-1">
                              <Star size={11} className="fill-amber-400 text-amber-400" />
                              <span style={{ color: '#1F2933', fontSize: '0.8rem' }}>{hotel.rating}</span>
                            </div>
                            <span className="px-2 py-0.5 rounded-lg text-xs font-semibold capitalize" style={{ backgroundColor: tc.bg, color: tc.color }}>
                              {hotel.type}
                            </span>
                          </div>
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>

              {filtered.length === 0 && (
                <div className="text-center py-14">
                  <Search size={28} className="mx-auto mb-3" style={{ color: '#D1D5DB' }} />
                  <p className="font-medium" style={{ color: '#6B7280', fontSize: '0.875rem' }}>No hotels match your search</p>
                </div>
              )}
            </div>
          </>
        )}

        {/* ── Price Management Tab ── */}
        {activeTab === 'prices' && <PriceManagement />}
      </div>

      {/* ── Add/Edit Modal ── */}
      {modalMode && (
        <div className="fixed inset-0 bg-black/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl shadow-2xl w-full max-w-2xl max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100 sticky top-0 bg-white rounded-t-2xl z-10">
              <div>
                <h2 className="font-bold" style={{ color: '#1F2933' }}>
                  {modalMode === 'add' ? 'Add New Hotel' : 'Edit Hotel'}
                </h2>
                <p style={{ color: '#9CA3AF', fontSize: '0.8rem' }}>
                  {modalMode === 'add' ? 'Fill in the details for the new property' : `Editing: ${editingHotel?.name}`}
                </p>
              </div>
              <button onClick={closeModal} className="p-2 rounded-xl hover:bg-gray-100 transition-colors">
                <X size={18} style={{ color: '#6B7280' }} />
              </button>
            </div>

            <div className="p-6 space-y-6">
              {/* Basic Info */}
              <div>
                <h3 className="text-xs font-bold uppercase tracking-wider mb-3 pb-2 border-b border-gray-100" style={{ color: '#9CA3AF' }}>
                  Basic Information
                </h3>
                <div className="space-y-3">
                  <div>
                    <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Hotel Name *</label>
                    <input
                      value={formData.name}
                      onChange={e => setFormData(p => ({ ...p, name: e.target.value }))}
                      placeholder="e.g. The Grand Palace Hotel"
                      className={inputClass}
                      style={{ color: '#1F2933' }}
                    />
                  </div>
                  <div className="grid grid-cols-2 gap-3">
                    <div>
                      <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Location (Display) *</label>
                      <input
                        value={formData.location}
                        onChange={e => setFormData(p => ({ ...p, location: e.target.value }))}
                        placeholder="e.g. Tokyo, Japan"
                        className={inputClass}
                        style={{ color: '#1F2933' }}
                      />
                    </div>
                    <div>
                      <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>City</label>
                      <input
                        value={formData.city}
                        onChange={e => setFormData(p => ({ ...p, city: e.target.value }))}
                        placeholder="e.g. Tokyo"
                        className={inputClass}
                        style={{ color: '#1F2933' }}
                      />
                    </div>
                  </div>
                  <div>
                    <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Country</label>
                    <input
                      value={formData.country}
                      onChange={e => setFormData(p => ({ ...p, country: e.target.value }))}
                      placeholder="e.g. Japan"
                      className={inputClass}
                      style={{ color: '#1F2933' }}
                    />
                  </div>
                </div>
              </div>

              {/* Pricing & Rating */}
              <div>
                <h3 className="text-xs font-bold uppercase tracking-wider mb-3 pb-2 border-b border-gray-100" style={{ color: '#9CA3AF' }}>
                  Pricing & Rating
                </h3>
                <div className="grid grid-cols-3 gap-3">
                  <div>
                    <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Price/Night (USD) *</label>
                    <div className="relative">
                      <span className="absolute left-3.5 top-1/2 -translate-y-1/2 font-medium" style={{ color: '#9CA3AF', fontSize: '0.875rem' }}>$</span>
                      <input
                        type="number" min="1"
                        value={formData.price}
                        onChange={e => setFormData(p => ({ ...p, price: +e.target.value }))}
                        className={inputClass}
                        style={{ color: '#1F2933', paddingLeft: '1.75rem' }}
                      />
                    </div>
                  </div>
                  <div>
                    <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Rating (1–5)</label>
                    <input
                      type="number" min="1" max="5" step="0.1"
                      value={formData.rating}
                      onChange={e => setFormData(p => ({ ...p, rating: +e.target.value }))}
                      className={inputClass}
                      style={{ color: '#1F2933' }}
                    />
                  </div>
                  <div>
                    <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Review Count</label>
                    <input
                      type="number" min="0"
                      value={formData.reviewCount}
                      onChange={e => setFormData(p => ({ ...p, reviewCount: +e.target.value }))}
                      className={inputClass}
                      style={{ color: '#1F2933' }}
                    />
                  </div>
                </div>
              </div>

              {/* Category */}
              <div>
                <h3 className="text-xs font-bold uppercase tracking-wider mb-3 pb-2 border-b border-gray-100" style={{ color: '#9CA3AF' }}>
                  Category
                </h3>
                <div className="grid grid-cols-2 gap-3 mb-3">
                  <div>
                    <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Hotel Type</label>
                    <select
                      value={formData.type}
                      onChange={e => setFormData(p => ({ ...p, type: e.target.value as Hotel['type'] }))}
                      className={inputClass + ' bg-transparent'}
                      style={{ color: '#1F2933' }}
                    >
                      {['luxury', 'budget', 'beach', 'city', 'mountain'].map(t => (
                        <option key={t} value={t}>{t.charAt(0).toUpperCase() + t.slice(1)}</option>
                      ))}
                    </select>
                  </div>
                  <div>
                    <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Property Type</label>
                    <select
                      value={formData.propertyType}
                      onChange={e => setFormData(p => ({ ...p, propertyType: e.target.value as Hotel['propertyType'] }))}
                      className={inputClass + ' bg-transparent'}
                      style={{ color: '#1F2933' }}
                    >
                      {['hotel', 'resort', 'villa', 'hostel'].map(t => (
                        <option key={t} value={t}>{t.charAt(0).toUpperCase() + t.slice(1)}</option>
                      ))}
                    </select>
                  </div>
                </div>
                <label className="flex items-center gap-2.5 cursor-pointer group">
                  <div
                    className="w-5 h-5 rounded-md border-2 flex items-center justify-center flex-shrink-0 transition-colors"
                    style={formData.featured
                      ? { backgroundColor: '#FF8C42', borderColor: '#FF8C42' }
                      : { borderColor: '#D1D5DB' }
                    }
                    onClick={() => setFormData(p => ({ ...p, featured: !p.featured }))}
                  >
                    {formData.featured && <Check size={12} className="text-white" />}
                  </div>
                  <span className="text-sm font-medium" style={{ color: '#374151' }}>
                    Featured hotel <span style={{ color: '#9CA3AF', fontWeight: 400 }}>(shown on homepage)</span>
                  </span>
                </label>
              </div>

              {/* Image */}
              <div>
                <h3 className="text-xs font-bold uppercase tracking-wider mb-3 pb-2 border-b border-gray-100" style={{ color: '#9CA3AF' }}>
                  Image
                </h3>
                <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Image URL</label>
                <input
                  value={formData.image}
                  onChange={e => setFormData(p => ({ ...p, image: e.target.value }))}
                  placeholder="https://images.unsplash.com/..."
                  className={inputClass}
                  style={{ color: '#1F2933' }}
                />
                {formData.image && (
                  <img
                    src={formData.image}
                    alt="Preview"
                    className="mt-3 w-full h-32 object-cover rounded-xl border border-gray-100"
                    onError={e => (e.currentTarget.style.display = 'none')}
                  />
                )}
              </div>

              {/* Amenities */}
              <div>
                <h3 className="text-xs font-bold uppercase tracking-wider mb-3 pb-2 border-b border-gray-100" style={{ color: '#9CA3AF' }}>
                  Amenities <span className="font-normal normal-case">({formData.amenities.length} selected)</span>
                </h3>
                <div className="flex flex-wrap gap-2">
                  {amenityOptions.map(a => (
                    <button
                      key={a} type="button"
                      onClick={() => toggleAmenity(a)}
                      className="px-3 py-1.5 rounded-xl text-xs font-semibold border transition-all"
                      style={formData.amenities.includes(a)
                        ? { backgroundColor: '#0F4C5C', color: 'white', borderColor: '#0F4C5C' }
                        : { backgroundColor: 'white', color: '#6B7280', borderColor: '#E5E7EB' }
                      }
                    >
                      {formData.amenities.includes(a) && '✓ '}
                      {a}
                    </button>
                  ))}
                </div>
              </div>

              {/* Description */}
              <div>
                <h3 className="text-xs font-bold uppercase tracking-wider mb-3 pb-2 border-b border-gray-100" style={{ color: '#9CA3AF' }}>
                  Description
                </h3>
                <textarea
                  value={formData.description}
                  onChange={e => setFormData(p => ({ ...p, description: e.target.value }))}
                  placeholder="Write a compelling description of the hotel..."
                  rows={4}
                  className={inputClass + ' resize-none'}
                  style={{ color: '#1F2933' }}
                />
              </div>

              {/* Actions */}
              <div className="flex gap-3 pt-2">
                <button
                  onClick={handleSave}
                  className="flex-1 py-3.5 rounded-xl text-white font-bold hover:opacity-90 transition-all active:scale-95"
                  style={{ backgroundColor: '#FF8C42' }}
                >
                  {modalMode === 'add' ? 'Add Hotel' : 'Save Changes'}
                </button>
                <button
                  onClick={closeModal}
                  className="px-5 py-3.5 rounded-xl border border-gray-200 font-semibold hover:bg-gray-50 transition-colors"
                  style={{ color: '#6B7280' }}
                >
                  Cancel
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* ── Delete Confirm Modal ── */}
      {deleteConfirm && (
        <div className="fixed inset-0 bg-black/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl shadow-2xl p-7 max-w-sm w-full">
            <div className="w-12 h-12 rounded-xl flex items-center justify-center mx-auto mb-4" style={{ backgroundColor: '#FEF2F2' }}>
              <Trash2 size={20} className="text-red-500" />
            </div>
            <h3 className="font-bold text-center mb-2" style={{ color: '#1F2933', fontSize: '1.1rem' }}>Delete Hotel?</h3>
            <p className="text-center mb-6" style={{ color: '#6B7280', fontSize: '0.875rem' }}>
              This will permanently remove <strong style={{ color: '#1F2933' }}>"{hotels.find(h => h.id === deleteConfirm)?.name}"</strong> from the system. This action cannot be undone.
            </p>
            <div className="flex gap-3">
              <button
                onClick={() => setDeleteConfirm(null)}
                className="flex-1 py-3 rounded-xl border border-gray-200 font-semibold hover:bg-gray-50 transition-colors"
                style={{ color: '#374151' }}
              >
                Cancel
              </button>
              <button
                onClick={() => handleDelete(deleteConfirm)}
                className="flex-1 py-3 rounded-xl text-white font-bold hover:opacity-90 transition-all"
                style={{ backgroundColor: '#EF4444' }}
              >
                Delete
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
