import { useState } from 'react';
import { Link } from 'react-router';
import {
  Calendar, MapPin, Heart, User, Clock,
  CheckCircle2, XCircle, Star, TrendingUp,
  Globe, CreditCard, ArrowRight, Plane,
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import { HotelCard } from '../components/HotelCard';

type Tab = 'bookings' | 'saved' | 'profile';

const statusConfig = {
  upcoming:  { label: 'Upcoming',  color: '#059669', bg: '#ECFDF5', border: '#A7F3D0', icon: Clock },
  past:      { label: 'Completed', color: '#6B7280', bg: '#F9FAFB', border: '#E5E7EB', icon: CheckCircle2 },
  cancelled: { label: 'Cancelled', color: '#EF4444', bg: '#FEF2F2', border: '#FECACA', icon: XCircle },
};

export function DashboardPage() {
  const { bookings, savedHotels, hotels, currentUser, isLoggedIn, login } = useApp();
  const [activeTab, setActiveTab] = useState<Tab>('bookings');
  const [profileForm, setProfileForm] = useState({
    name: currentUser.name,
    email: currentUser.email,
    phone: '+1 (555) 123-4567',
    nationality: 'American',
    language: 'English',
  });
  const [savedSuccess, setSavedSuccess] = useState(false);

  const savedHotelObjects = hotels.filter(h => savedHotels.includes(h.id));
  const upcomingBookings = bookings.filter(b => b.status === 'upcoming');
  const pastBookings = bookings.filter(b => b.status === 'past');
  const totalSpent = bookings.reduce((acc, b) => acc + b.totalPrice, 0);

  const formatDate = (d: string) =>
    new Date(d + 'T12:00:00').toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });

  if (!isLoggedIn) {
    return (
      <div className="flex flex-col items-center justify-center min-h-[70vh] px-4">
        <div className="w-20 h-20 rounded-2xl flex items-center justify-center mb-5" style={{ backgroundColor: '#E8F4F7' }}>
          <User size={36} style={{ color: '#0F4C5C' }} />
        </div>
        <h2 className="font-bold mb-2" style={{ color: '#1F2933', fontSize: '1.5rem' }}>Sign in to continue</h2>
        <p className="mb-7 text-center max-w-sm" style={{ color: '#6B7280', fontSize: '0.9rem' }}>
          Access your bookings, saved hotels, and travel profile
        </p>
        <button
          onClick={login}
          className="px-8 py-3.5 rounded-xl text-white font-semibold hover:opacity-90 transition-all active:scale-95"
          style={{ backgroundColor: '#FF8C42' }}
        >
          Sign In (Demo)
        </button>
      </div>
    );
  }

  const tabs: { id: Tab; label: string; icon: typeof Calendar; count?: number }[] = [
    { id: 'bookings', label: 'My Bookings', icon: Calendar, count: bookings.length },
    { id: 'saved',    label: 'Saved Hotels', icon: Heart, count: savedHotels.length },
    { id: 'profile',  label: 'Profile', icon: User },
  ];

  return (
    <div style={{ backgroundColor: '#F8FAFC', minHeight: '100vh' }}>
      {/* ── Profile Header ── */}
      <div style={{ backgroundColor: '#0F4C5C' }} className="px-4 sm:px-6 pt-10 pb-16">
        <div className="max-w-7xl mx-auto">
          <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-6">
            <div className="flex items-center gap-4">
              <div
                className="w-16 h-16 rounded-2xl flex items-center justify-center text-white font-black shadow-lg flex-shrink-0"
                style={{ backgroundColor: '#FF8C42', fontSize: '1.25rem' }}
              >
                {currentUser.name.split(' ').map(n => n[0]).join('')}
              </div>
              <div>
                <p className="text-white/60 text-sm mb-0.5">Welcome back</p>
                <h1 className="text-white font-bold" style={{ fontSize: '1.375rem' }}>{currentUser.name}</h1>
                <p className="text-white/50 text-sm">{currentUser.email}</p>
              </div>
            </div>

            <div className="flex gap-6 sm:gap-8">
              {[
                { label: 'Total Trips', value: bookings.length, icon: Plane },
                { label: 'Saved', value: savedHotels.length, icon: Heart },
                { label: 'Total Spent', value: `$${(totalSpent / 1000).toFixed(1)}k`, icon: CreditCard },
              ].map(s => (
                <div key={s.label} className="text-center">
                  <p className="text-white font-black" style={{ fontSize: '1.375rem' }}>{s.value}</p>
                  <p className="text-white/50 text-xs mt-0.5">{s.label}</p>
                </div>
              ))}
            </div>
          </div>
        </div>
      </div>

      <div className="max-w-7xl mx-auto px-4 sm:px-6 -mt-10 pb-16">
        {/* ── Tabs ── */}
        <div className="bg-white rounded-2xl border border-gray-100 shadow-sm mb-6 flex overflow-hidden">
          {tabs.map(tab => {
            const Icon = tab.icon;
            const isActive = activeTab === tab.id;
            return (
              <button
                key={tab.id}
                onClick={() => setActiveTab(tab.id)}
                className="flex-1 flex items-center justify-center gap-2 py-4 text-sm font-semibold transition-all relative"
                style={{ color: isActive ? '#0F4C5C' : '#6B7280' }}
              >
                {isActive && (
                  <div className="absolute bottom-0 left-0 right-0 h-0.5 rounded-t-full" style={{ backgroundColor: '#0F4C5C' }} />
                )}
                <Icon size={15} />
                <span className="hidden sm:inline">{tab.label}</span>
                {tab.count !== undefined && (
                  <span
                    className="px-1.5 py-0.5 rounded-full text-xs font-bold min-w-[1.25rem] text-center"
                    style={isActive
                      ? { backgroundColor: '#0F4C5C', color: 'white' }
                      : { backgroundColor: '#F3F4F6', color: '#6B7280' }
                    }
                  >
                    {tab.count}
                  </span>
                )}
              </button>
            );
          })}
        </div>

        {/* ── Bookings Tab ── */}
        {activeTab === 'bookings' && (
          <div>
            {bookings.length === 0 ? (
              <div className="text-center py-20 bg-white rounded-2xl border border-gray-100">
                <div className="w-16 h-16 rounded-2xl flex items-center justify-center mx-auto mb-4" style={{ backgroundColor: '#E8F4F7' }}>
                  <Calendar size={28} style={{ color: '#0F4C5C' }} />
                </div>
                <h3 className="font-bold mb-2" style={{ color: '#1F2933', fontSize: '1.1rem' }}>No trips yet</h3>
                <p className="mb-5" style={{ color: '#6B7280', fontSize: '0.875rem' }}>Start exploring and make your first booking</p>
                <Link
                  to="/search"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-xl text-white text-sm font-semibold"
                  style={{ backgroundColor: '#FF8C42' }}
                >
                  Explore Hotels <ArrowRight size={14} />
                </Link>
              </div>
            ) : (
              <div className="space-y-8">
                {upcomingBookings.length > 0 && (
                  <div>
                    <h2 className="font-bold mb-4 flex items-center gap-2" style={{ color: '#1F2933', fontSize: '1rem' }}>
                      <span className="w-2 h-2 rounded-full bg-green-500" />
                      Upcoming Trips
                      <span className="text-sm font-normal" style={{ color: '#9CA3AF' }}>({upcomingBookings.length})</span>
                    </h2>
                    <div className="space-y-4">
                      {upcomingBookings.map(booking => {
                        const status = statusConfig[booking.status];
                        const StatusIcon = status.icon;
                        const nights = Math.max(1, Math.ceil((new Date(booking.checkOut).getTime() - new Date(booking.checkIn).getTime()) / 86400000));
                        return (
                          <div
                            key={booking.id}
                            className="bg-white rounded-2xl border border-gray-100 shadow-sm hover:shadow-md transition-all duration-200 overflow-hidden"
                          >
                            <div className="flex flex-col sm:flex-row">
                              <div className="relative w-full sm:w-36 h-36 sm:h-auto flex-shrink-0">
                                <img src={booking.hotelImage} alt={booking.hotelName} className="w-full h-full object-cover" />
                              </div>
                              <div className="flex-1 p-5">
                                <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-3 mb-3">
                                  <div>
                                    <h3 className="font-bold mb-1" style={{ color: '#1F2933', fontSize: '1rem' }}>
                                      {booking.hotelName}
                                    </h3>
                                    <div className="flex items-center gap-1.5" style={{ color: '#6B7280' }}>
                                      <MapPin size={12} />
                                      <span style={{ fontSize: '0.875rem' }}>{booking.location}</span>
                                    </div>
                                  </div>
                                  <span
                                    className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-xs font-semibold self-start flex-shrink-0"
                                    style={{ backgroundColor: status.bg, color: status.color, border: `1px solid ${status.border}` }}
                                  >
                                    <StatusIcon size={11} />
                                    {status.label}
                                  </span>
                                </div>

                                <div className="flex flex-wrap gap-4 mb-4">
                                  <div className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg" style={{ backgroundColor: '#F0FAF7', color: '#0F4C5C' }}>
                                    <Calendar size={12} />
                                    <span style={{ fontSize: '0.8rem', fontWeight: 600 }}>{formatDate(booking.checkIn)}</span>
                                    <span style={{ color: '#9CA3AF' }}>→</span>
                                    <span style={{ fontSize: '0.8rem', fontWeight: 600 }}>{formatDate(booking.checkOut)}</span>
                                  </div>
                                  <div className="flex items-center gap-1 text-sm" style={{ color: '#6B7280' }}>
                                    <span>{nights} night{nights > 1 ? 's' : ''}</span>
                                    <span>·</span>
                                    <span>{booking.guests} guest{booking.guests > 1 ? 's' : ''}</span>
                                  </div>
                                </div>

                                <div className="flex items-center justify-between">
                                  <div className="flex items-baseline gap-1">
                                    <span className="font-black" style={{ color: '#0F4C5C', fontSize: '1.25rem' }}>${booking.totalPrice.toLocaleString()}</span>
                                    <span style={{ color: '#9CA3AF', fontSize: '0.8rem' }}>total</span>
                                  </div>
                                  <div className="flex items-center gap-2">
                                    <Link
                                      to={`/hotel/${booking.hotelId}`}
                                      className="px-4 py-2 rounded-lg text-sm font-semibold border hover:bg-gray-50 transition-colors"
                                      style={{ color: '#374151', borderColor: '#E5E7EB' }}
                                    >
                                      View Hotel
                                    </Link>
                                    <span className="px-3 py-2 rounded-lg text-xs font-mono border" style={{ color: '#9CA3AF', borderColor: '#E5E7EB', backgroundColor: '#F9FAFB' }}>
                                      {booking.id}
                                    </span>
                                  </div>
                                </div>
                              </div>
                            </div>
                          </div>
                        );
                      })}
                    </div>
                  </div>
                )}

                {pastBookings.length > 0 && (
                  <div>
                    <h2 className="font-bold mb-4 flex items-center gap-2" style={{ color: '#1F2933', fontSize: '1rem' }}>
                      <span className="w-2 h-2 rounded-full bg-gray-400" />
                      Past Trips
                      <span className="text-sm font-normal" style={{ color: '#9CA3AF' }}>({pastBookings.length})</span>
                    </h2>
                    <div className="space-y-3">
                      {pastBookings.map(booking => {
                        const status = statusConfig[booking.status];
                        const StatusIcon = status.icon;
                        const nights = Math.max(1, Math.ceil((new Date(booking.checkOut).getTime() - new Date(booking.checkIn).getTime()) / 86400000));
                        return (
                          <div
                            key={booking.id}
                            className="bg-white rounded-xl border border-gray-100 shadow-sm p-4 flex flex-col sm:flex-row gap-4 hover:bg-gray-50/50 transition-colors"
                          >
                            <img
                              src={booking.hotelImage}
                              alt={booking.hotelName}
                              className="w-full sm:w-20 h-20 rounded-xl object-cover flex-shrink-0"
                              style={{ filter: 'grayscale(30%)' }}
                            />
                            <div className="flex-1 min-w-0">
                              <div className="flex items-start justify-between gap-2 mb-1">
                                <h3 className="font-semibold" style={{ color: '#4B5563', fontSize: '0.9rem' }}>{booking.hotelName}</h3>
                                <span
                                  className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-semibold self-start flex-shrink-0"
                                  style={{ backgroundColor: status.bg, color: status.color }}
                                >
                                  <StatusIcon size={10} />
                                  {status.label}
                                </span>
                              </div>
                              <div className="flex flex-wrap items-center gap-x-3 gap-y-1 mb-2" style={{ color: '#9CA3AF', fontSize: '0.8rem' }}>
                                <span className="flex items-center gap-1"><MapPin size={10} />{booking.location}</span>
                                <span>{formatDate(booking.checkIn)} — {formatDate(booking.checkOut)}</span>
                                <span>{nights} nights</span>
                              </div>
                              <div className="flex items-center justify-between">
                                <span className="font-semibold" style={{ color: '#6B7280', fontSize: '0.9rem' }}>${booking.totalPrice.toLocaleString()}</span>
                                <Link
                                  to={`/hotel/${booking.hotelId}`}
                                  className="text-xs font-semibold flex items-center gap-1 hover:gap-1.5 transition-all"
                                  style={{ color: '#FF8C42' }}
                                >
                                  Book again <ArrowRight size={11} />
                                </Link>
                              </div>
                            </div>
                          </div>
                        );
                      })}
                    </div>
                  </div>
                )}
              </div>
            )}
          </div>
        )}

        {/* ── Saved Tab ── */}
        {activeTab === 'saved' && (
          <div>
            {savedHotelObjects.length === 0 ? (
              <div className="text-center py-20 bg-white rounded-2xl border border-gray-100">
                <div className="w-16 h-16 rounded-2xl flex items-center justify-center mx-auto mb-4" style={{ backgroundColor: '#FEF2F2' }}>
                  <Heart size={28} className="text-red-400" />
                </div>
                <h3 className="font-bold mb-2" style={{ color: '#1F2933', fontSize: '1.1rem' }}>No saved hotels yet</h3>
                <p className="mb-5" style={{ color: '#6B7280', fontSize: '0.875rem' }}>Browse and click the ♡ icon to save hotels you love</p>
                <Link
                  to="/search"
                  className="inline-flex items-center gap-2 px-6 py-3 rounded-xl text-white text-sm font-semibold"
                  style={{ backgroundColor: '#FF8C42' }}
                >
                  Browse Hotels <ArrowRight size={14} />
                </Link>
              </div>
            ) : (
              <>
                <div className="flex items-center justify-between mb-5">
                  <h2 className="font-bold" style={{ color: '#1F2933', fontSize: '1rem' }}>
                    Saved Hotels <span className="font-normal" style={{ color: '#9CA3AF' }}>({savedHotelObjects.length})</span>
                  </h2>
                </div>
                <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-5">
                  {savedHotelObjects.map(hotel => (
                    <HotelCard key={hotel.id} hotel={hotel} />
                  ))}
                </div>
              </>
            )}
          </div>
        )}

        {/* ── Profile Tab ── */}
        {activeTab === 'profile' && (
          <div className="max-w-2xl space-y-5">
            {/* Personal Info */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6">
              <div className="flex items-center justify-between mb-5">
                <h2 className="font-bold" style={{ color: '#1F2933', fontSize: '1rem' }}>Personal Information</h2>
                <span className="text-xs px-2.5 py-1 rounded-full border border-gray-200 font-medium" style={{ color: '#9CA3AF' }}>Demo Profile</span>
              </div>

              <div className="flex items-center gap-4 mb-6 pb-6 border-b border-gray-100">
                <div
                  className="w-16 h-16 rounded-2xl flex items-center justify-center text-white font-black flex-shrink-0"
                  style={{ backgroundColor: '#0F4C5C', fontSize: '1.25rem' }}
                >
                  {currentUser.name.split(' ').map(n => n[0]).join('')}
                </div>
                <div>
                  <p className="font-bold" style={{ color: '#1F2933' }}>{currentUser.name}</p>
                  <p style={{ color: '#6B7280', fontSize: '0.875rem' }}>Member since Jan 2025</p>
                  <button className="text-xs font-medium mt-1 hover:underline" style={{ color: '#0F4C5C' }}>Change photo</button>
                </div>
              </div>

              <div className="space-y-4">
                {[
                  { label: 'Full Name', key: 'name', type: 'text', placeholder: 'Your full name' },
                  { label: 'Email Address', key: 'email', type: 'email', placeholder: 'your@email.com' },
                  { label: 'Phone Number', key: 'phone', type: 'tel', placeholder: '+1 (555) 000-0000' },
                ].map(field => (
                  <div key={field.key}>
                    <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>{field.label}</label>
                    <input
                      type={field.type}
                      value={profileForm[field.key as keyof typeof profileForm]}
                      onChange={e => setProfileForm(p => ({ ...p, [field.key]: e.target.value }))}
                      placeholder={field.placeholder}
                      className="w-full border border-gray-200 rounded-xl px-4 py-3 text-sm outline-none hover:border-gray-300 focus:border-[#0F4C5C] focus:ring-2 focus:ring-[#0F4C5C]/10 transition-all"
                      style={{ color: '#1F2933' }}
                    />
                  </div>
                ))}

                <div className="grid grid-cols-2 gap-4">
                  <div>
                    <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Nationality</label>
                    <select
                      value={profileForm.nationality}
                      onChange={e => setProfileForm(p => ({ ...p, nationality: e.target.value }))}
                      className="w-full border border-gray-200 rounded-xl px-4 py-3 text-sm outline-none bg-transparent hover:border-gray-300 focus:border-[#0F4C5C] transition-all"
                      style={{ color: '#1F2933' }}
                    >
                      {['American', 'British', 'French', 'German', 'Japanese', 'Australian', 'Canadian'].map(n => (
                        <option key={n}>{n}</option>
                      ))}
                    </select>
                  </div>
                  <div>
                    <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>Language</label>
                    <select
                      value={profileForm.language}
                      onChange={e => setProfileForm(p => ({ ...p, language: e.target.value }))}
                      className="w-full border border-gray-200 rounded-xl px-4 py-3 text-sm outline-none bg-transparent hover:border-gray-300 focus:border-[#0F4C5C] transition-all"
                      style={{ color: '#1F2933' }}
                    >
                      {['English', 'French', 'German', 'Spanish', 'Japanese', 'Chinese'].map(l => (
                        <option key={l}>{l}</option>
                      ))}
                    </select>
                  </div>
                </div>
              </div>

              <div className="flex gap-3 mt-6">
                <button
                  onClick={() => { setSavedSuccess(true); setTimeout(() => setSavedSuccess(false), 2500); }}
                  className="px-5 py-2.5 rounded-xl text-white text-sm font-semibold hover:opacity-90 transition-all flex items-center gap-2"
                  style={{ backgroundColor: savedSuccess ? '#059669' : '#0F4C5C' }}
                >
                  {savedSuccess ? <><CheckCircle2 size={15} /> Saved!</> : 'Save Changes'}
                </button>
                <button
                  onClick={() => setProfileForm({ name: currentUser.name, email: currentUser.email, phone: '+1 (555) 123-4567', nationality: 'American', language: 'English' })}
                  className="px-5 py-2.5 rounded-xl border border-gray-200 text-sm font-medium hover:bg-gray-50 transition-colors"
                  style={{ color: '#6B7280' }}
                >
                  Reset
                </button>
              </div>
            </div>

            {/* Travel Stats */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6">
              <h2 className="font-bold mb-5" style={{ color: '#1F2933', fontSize: '1rem' }}>Travel Statistics</h2>
              <div className="grid grid-cols-2 gap-4">
                {[
                  { label: 'Total Trips',       value: bookings.length,                                                                          icon: Plane,      color: '#0F4C5C', bg: '#E8F4F7' },
                  { label: 'Countries Visited',  value: new Set(bookings.map(b => b.location.split(', ')[1] || b.location)).size,                 icon: Globe,      color: '#7C3AED', bg: '#F5F3FF' },
                  { label: 'Total Spent',        value: `$${totalSpent.toLocaleString()}`,                                                        icon: CreditCard, color: '#047857', bg: '#ECFDF5' },
                  { label: 'Hotels Saved',       value: savedHotels.length,                                                                       icon: Heart,      color: '#EF4444', bg: '#FEF2F2' },
                ].map(stat => {
                  const Icon = stat.icon;
                  return (
                    <div key={stat.label} className="p-4 rounded-xl border border-gray-100" style={{ backgroundColor: '#F8FAFC' }}>
                      <div className="w-9 h-9 rounded-lg flex items-center justify-center mb-3" style={{ backgroundColor: stat.bg }}>
                        <Icon size={16} style={{ color: stat.color }} />
                      </div>
                      <p className="font-black mb-0.5" style={{ color: '#1F2933', fontSize: '1.375rem' }}>{stat.value}</p>
                      <p style={{ color: '#6B7280', fontSize: '0.8rem' }}>{stat.label}</p>
                    </div>
                  );
                })}
              </div>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
