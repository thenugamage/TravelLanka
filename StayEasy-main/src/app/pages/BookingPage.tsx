import { useState } from 'react';
import { useParams, useSearchParams, useNavigate, Link } from 'react-router';
import {
  MapPin, Star, Calendar, Users, ShieldCheck,
  CheckCircle2, ArrowLeft, Info, Tag, CreditCard,
  Phone, Mail, User, MessageSquare
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import { Booking } from '../data/hotels';

export function BookingPage() {
  const { id } = useParams<{ id: string }>();
  const [searchParams] = useSearchParams();
  const navigate = useNavigate();
  const { getHotelById, addBooking, currentUser, isLoggedIn } = useApp();

  const hotel = getHotelById(id || '');

  const today = new Date().toISOString().split('T')[0];
  const tomorrow = new Date(Date.now() + 86400000).toISOString().split('T')[0];

  const [checkIn] = useState(searchParams.get('checkIn') || today);
  const [checkOut] = useState(searchParams.get('checkOut') || tomorrow);
  const [guests] = useState(+(searchParams.get('guests') || '2'));

  const [form, setForm] = useState({
    firstName: isLoggedIn ? currentUser.name.split(' ')[0] : '',
    lastName: isLoggedIn ? (currentUser.name.split(' ')[1] || '') : '',
    email: isLoggedIn ? currentUser.email : '',
    phone: '',
    specialRequests: '',
  });

  const [errors, setErrors] = useState<Record<string, string>>({});
  const [confirmed, setConfirmed] = useState(false);
  const [bookingId, setBookingId] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);

  if (!hotel) {
    return (
      <div className="flex flex-col items-center justify-center min-h-[60vh]">
        <h2 className="font-bold mb-2" style={{ color: '#1F2933', fontSize: '1.25rem' }}>Hotel not found</h2>
        <Link to="/search" className="text-sm font-medium mt-2" style={{ color: '#0F4C5C' }}>← Back to search</Link>
      </div>
    );
  }

  const nights = Math.max(1, Math.ceil((new Date(checkOut).getTime() - new Date(checkIn).getTime()) / 86400000));
  const subtotal = hotel.price * nights;
  const tax = Math.round(subtotal * 0.12);
  const serviceFee = Math.round(subtotal * 0.05);
  const total = subtotal + tax + serviceFee;

  const formatDate = (d: string) => new Date(d + 'T12:00:00').toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric', year: 'numeric' });

  const validate = () => {
    const e: Record<string, string> = {};
    if (!form.firstName.trim()) e.firstName = 'Required';
    if (!form.lastName.trim()) e.lastName = 'Required';
    if (!form.email.trim()) e.email = 'Required';
    else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(form.email)) e.email = 'Enter a valid email address';
    setErrors(e);
    return Object.keys(e).length === 0;
  };

  const handleConfirm = async () => {
    if (!validate()) return;
    setIsSubmitting(true);

    // Simulate processing
    await new Promise(r => setTimeout(r, 800));

    const newId = 'BK-' + Math.random().toString(36).substring(2, 8).toUpperCase();
    const booking: Booking = {
      id: newId,
      hotelId: hotel.id,
      hotelName: hotel.name,
      hotelImage: hotel.image,
      location: hotel.location,
      checkIn,
      checkOut,
      guests,
      guestName: `${form.firstName} ${form.lastName}`,
      guestEmail: form.email,
      pricePerNight: hotel.price,
      totalPrice: total,
      status: 'upcoming',
      createdAt: today,
    };
    addBooking(booking);
    setBookingId(newId);
    setIsSubmitting(false);
    setConfirmed(true);
  };

  // ── Confirmation Screen ──
  if (confirmed) {
    return (
      <div className="min-h-[80vh] flex items-center justify-center px-4 py-12" style={{ backgroundColor: '#F8FAFC' }}>
        <div className="w-full max-w-md">
          <div className="bg-white rounded-3xl border border-gray-100 shadow-xl p-8 text-center">
            {/* Success icon */}
            <div className="relative w-20 h-20 mx-auto mb-6">
              <div className="w-20 h-20 rounded-full flex items-center justify-center" style={{ backgroundColor: '#ECFDF5' }}>
                <CheckCircle2 size={42} className="text-green-500" />
              </div>
            </div>

            <h2 className="mb-2" style={{ color: '#1F2933', fontSize: '1.625rem', fontWeight: 800 }}>Booking Confirmed!</h2>
            <p className="mb-5" style={{ color: '#6B7280', fontSize: '0.9rem' }}>
              Your reservation has been placed successfully. A confirmation has been sent to <strong style={{ color: '#1F2933' }}>{form.email}</strong>.
            </p>

            {/* Booking ID */}
            <div className="inline-flex items-center gap-2 px-4 py-2 rounded-xl border border-gray-200 mb-6" style={{ backgroundColor: '#F8FAFC' }}>
              <Tag size={13} style={{ color: '#0F4C5C' }} />
              <span className="font-mono font-bold" style={{ color: '#0F4C5C', fontSize: '0.9rem' }}>{bookingId}</span>
            </div>

            {/* Summary */}
            <div className="rounded-2xl border border-gray-100 p-5 mb-6 text-left" style={{ backgroundColor: '#F8FAFC' }}>
              <div className="flex items-center gap-3 mb-4">
                <img src={hotel.image} alt={hotel.name} className="w-14 h-14 rounded-xl object-cover flex-shrink-0" />
                <div>
                  <p className="font-bold" style={{ color: '#1F2933', fontSize: '0.9rem' }}>{hotel.name}</p>
                  <div className="flex items-center gap-1 mt-0.5" style={{ color: '#6B7280' }}>
                    <MapPin size={11} />
                    <span style={{ fontSize: '0.8rem' }}>{hotel.location}</span>
                  </div>
                </div>
              </div>

              <div className="space-y-2">
                <div className="flex justify-between" style={{ fontSize: '0.875rem' }}>
                  <span style={{ color: '#6B7280' }}>Check-in</span>
                  <span className="font-semibold" style={{ color: '#1F2933' }}>{formatDate(checkIn)}</span>
                </div>
                <div className="flex justify-between" style={{ fontSize: '0.875rem' }}>
                  <span style={{ color: '#6B7280' }}>Check-out</span>
                  <span className="font-semibold" style={{ color: '#1F2933' }}>{formatDate(checkOut)}</span>
                </div>
                <div className="flex justify-between" style={{ fontSize: '0.875rem' }}>
                  <span style={{ color: '#6B7280' }}>{nights} night{nights > 1 ? 's' : ''} · {guests} guest{guests > 1 ? 's' : ''}</span>
                  <span className="font-semibold" style={{ color: '#1F2933' }}>${subtotal.toLocaleString()}</span>
                </div>
                <div className="border-t border-gray-200 pt-2 flex justify-between font-bold">
                  <span style={{ color: '#1F2933' }}>Total paid</span>
                  <span style={{ color: '#0F4C5C', fontSize: '1.05rem' }}>${total.toLocaleString()}</span>
                </div>
              </div>
            </div>

            <div className="flex gap-3">
              <Link
                to="/dashboard"
                className="flex-1 py-3 rounded-xl border border-gray-200 text-sm font-semibold hover:bg-gray-50 transition-colors text-center"
                style={{ color: '#374151' }}
              >
                My Bookings
              </Link>
              <Link
                to="/"
                className="flex-1 py-3 rounded-xl text-white text-sm font-semibold hover:opacity-90 transition-all text-center"
                style={{ backgroundColor: '#0F4C5C' }}
              >
                Back to Home
              </Link>
            </div>

            <p className="text-xs mt-4" style={{ color: '#9CA3AF' }}>
              ⚡ Demo booking · No actual charges or reservations made
            </p>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div style={{ backgroundColor: '#F8FAFC', minHeight: '100vh' }}>
      <div className="max-w-5xl mx-auto px-4 sm:px-6 py-8">
        {/* Back */}
        <button
          onClick={() => navigate(-1)}
          className="inline-flex items-center gap-1.5 text-sm font-medium mb-6 hover:gap-2 transition-all"
          style={{ color: '#0F4C5C' }}
        >
          <ArrowLeft size={15} /> Back to hotel
        </button>

        <h1 className="mb-2" style={{ color: '#1F2933', fontSize: '1.5rem', fontWeight: 800, letterSpacing: '-0.01em' }}>
          Complete your booking
        </h1>
        <p className="mb-8" style={{ color: '#6B7280', fontSize: '0.9rem' }}>
          Review your details and confirm your reservation
        </p>

        <div className="grid grid-cols-1 lg:grid-cols-5 gap-8">
          {/* ── Booking Form ── */}
          <div className="lg:col-span-3 space-y-5">

            {/* Stay Details */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6">
              <h2 className="font-bold mb-4" style={{ color: '#1F2933', fontSize: '1rem' }}>Your stay</h2>
              <div className="grid grid-cols-3 gap-3">
                <div className="col-span-1 p-3 rounded-xl" style={{ backgroundColor: '#F8FAFC', border: '1px solid #F1F5F9' }}>
                  <div className="flex items-center gap-1.5 mb-1.5">
                    <Calendar size={13} style={{ color: '#0F4C5C' }} />
                    <p className="text-xs font-bold uppercase tracking-wide" style={{ color: '#6B7280', letterSpacing: '0.06em' }}>Check-in</p>
                  </div>
                  <p className="font-semibold" style={{ color: '#1F2933', fontSize: '0.8rem' }}>{formatDate(checkIn)}</p>
                </div>
                <div className="col-span-1 p-3 rounded-xl" style={{ backgroundColor: '#F8FAFC', border: '1px solid #F1F5F9' }}>
                  <div className="flex items-center gap-1.5 mb-1.5">
                    <Calendar size={13} style={{ color: '#0F4C5C' }} />
                    <p className="text-xs font-bold uppercase tracking-wide" style={{ color: '#6B7280', letterSpacing: '0.06em' }}>Check-out</p>
                  </div>
                  <p className="font-semibold" style={{ color: '#1F2933', fontSize: '0.8rem' }}>{formatDate(checkOut)}</p>
                </div>
                <div className="col-span-1 p-3 rounded-xl" style={{ backgroundColor: '#F8FAFC', border: '1px solid #F1F5F9' }}>
                  <div className="flex items-center gap-1.5 mb-1.5">
                    <Users size={13} style={{ color: '#0F4C5C' }} />
                    <p className="text-xs font-bold uppercase tracking-wide" style={{ color: '#6B7280', letterSpacing: '0.06em' }}>Guests</p>
                  </div>
                  <p className="font-semibold" style={{ color: '#1F2933', fontSize: '0.8rem' }}>{guests} {guests === 1 ? 'Guest' : 'Guests'}</p>
                </div>
              </div>
            </div>

            {/* Guest Information */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6">
              <div className="flex items-center gap-2 mb-5">
                <User size={16} style={{ color: '#0F4C5C' }} />
                <h2 className="font-bold" style={{ color: '#1F2933', fontSize: '1rem' }}>Guest Information</h2>
              </div>

              <div className="grid grid-cols-2 gap-4 mb-4">
                <div>
                  <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>
                    First Name <span style={{ color: '#EF4444' }}>*</span>
                  </label>
                  <input
                    value={form.firstName}
                    onChange={e => setForm(p => ({ ...p, firstName: e.target.value }))}
                    placeholder="John"
                    className={`w-full border rounded-xl px-4 py-3 text-sm outline-none transition-all ${
                      errors.firstName
                        ? 'border-red-300 bg-red-50'
                        : 'border-gray-200 hover:border-gray-300 focus:border-[#0F4C5C] focus:ring-2 focus:ring-[#0F4C5C]/10'
                    }`}
                    style={{ color: '#1F2933' }}
                  />
                  {errors.firstName && <p className="text-xs text-red-500 mt-1 flex items-center gap-1"><Info size={10} />{errors.firstName}</p>}
                </div>
                <div>
                  <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>
                    Last Name <span style={{ color: '#EF4444' }}>*</span>
                  </label>
                  <input
                    value={form.lastName}
                    onChange={e => setForm(p => ({ ...p, lastName: e.target.value }))}
                    placeholder="Doe"
                    className={`w-full border rounded-xl px-4 py-3 text-sm outline-none transition-all ${
                      errors.lastName
                        ? 'border-red-300 bg-red-50'
                        : 'border-gray-200 hover:border-gray-300 focus:border-[#0F4C5C] focus:ring-2 focus:ring-[#0F4C5C]/10'
                    }`}
                    style={{ color: '#1F2933' }}
                  />
                  {errors.lastName && <p className="text-xs text-red-500 mt-1 flex items-center gap-1"><Info size={10} />{errors.lastName}</p>}
                </div>
              </div>

              <div className="mb-4">
                <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>
                  Email Address <span style={{ color: '#EF4444' }}>*</span>
                </label>
                <div className="relative">
                  <Mail size={15} className="absolute left-3.5 top-1/2 -translate-y-1/2" style={{ color: '#9CA3AF' }} />
                  <input
                    type="email"
                    value={form.email}
                    onChange={e => setForm(p => ({ ...p, email: e.target.value }))}
                    placeholder="john@example.com"
                    className={`w-full border rounded-xl pl-10 pr-4 py-3 text-sm outline-none transition-all ${
                      errors.email
                        ? 'border-red-300 bg-red-50'
                        : 'border-gray-200 hover:border-gray-300 focus:border-[#0F4C5C] focus:ring-2 focus:ring-[#0F4C5C]/10'
                    }`}
                    style={{ color: '#1F2933' }}
                  />
                </div>
                {errors.email && <p className="text-xs text-red-500 mt-1 flex items-center gap-1"><Info size={10} />{errors.email}</p>}
              </div>

              <div>
                <label className="block text-sm font-semibold mb-1.5" style={{ color: '#374151' }}>
                  Phone Number <span className="font-normal" style={{ color: '#9CA3AF' }}>(optional)</span>
                </label>
                <div className="relative">
                  <Phone size={15} className="absolute left-3.5 top-1/2 -translate-y-1/2" style={{ color: '#9CA3AF' }} />
                  <input
                    type="tel"
                    value={form.phone}
                    onChange={e => setForm(p => ({ ...p, phone: e.target.value }))}
                    placeholder="+1 (555) 000-0000"
                    className="w-full border border-gray-200 rounded-xl pl-10 pr-4 py-3 text-sm outline-none hover:border-gray-300 focus:border-[#0F4C5C] focus:ring-2 focus:ring-[#0F4C5C]/10 transition-all"
                    style={{ color: '#1F2933' }}
                  />
                </div>
              </div>
            </div>

            {/* Special Requests */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6">
              <div className="flex items-center gap-2 mb-2">
                <MessageSquare size={16} style={{ color: '#0F4C5C' }} />
                <h2 className="font-bold" style={{ color: '#1F2933', fontSize: '1rem' }}>Special Requests</h2>
                <span className="ml-1 text-xs px-2 py-0.5 rounded-full" style={{ backgroundColor: '#F3F4F6', color: '#9CA3AF' }}>Optional</span>
              </div>
              <p className="text-xs mb-3" style={{ color: '#6B7280' }}>
                We'll forward these to the property — requests are not guaranteed.
              </p>
              <textarea
                value={form.specialRequests}
                onChange={e => setForm(p => ({ ...p, specialRequests: e.target.value }))}
                placeholder="E.g. early check-in, high floor room, celebrating anniversary, dietary requirements..."
                rows={4}
                className="w-full border border-gray-200 rounded-xl px-4 py-3 text-sm outline-none hover:border-gray-300 focus:border-[#0F4C5C] focus:ring-2 focus:ring-[#0F4C5C]/10 transition-all resize-none"
                style={{ color: '#1F2933' }}
              />
            </div>

            {/* Payment Section (decorative for demo) */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6">
              <div className="flex items-center gap-2 mb-4">
                <CreditCard size={16} style={{ color: '#0F4C5C' }} />
                <h2 className="font-bold" style={{ color: '#1F2933', fontSize: '1rem' }}>Payment</h2>
              </div>
              <div className="flex items-start gap-3 p-4 rounded-xl" style={{ backgroundColor: '#FFFBEB', border: '1px solid #FDE68A' }}>
                <Info size={15} className="text-amber-500 flex-shrink-0 mt-0.5" />
                <div>
                  <p className="font-semibold text-amber-800" style={{ fontSize: '0.875rem' }}>Demo Platform</p>
                  <p className="text-amber-700 mt-0.5" style={{ fontSize: '0.8rem' }}>
                    This is a prototype booking system. No real payment is processed and no actual reservation is created.
                  </p>
                </div>
              </div>
            </div>
          </div>

          {/* ── Order Summary ── */}
          <div className="lg:col-span-2">
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6 sticky top-28">
              {/* Hotel card */}
              <div className="flex gap-3 mb-5 pb-5 border-b border-gray-100">
                <img src={hotel.image} alt={hotel.name} className="w-20 h-20 rounded-xl object-cover flex-shrink-0" />
                <div className="min-w-0">
                  <p className="font-bold mb-1 line-clamp-2" style={{ color: '#1F2933', fontSize: '0.9rem' }}>{hotel.name}</p>
                  <div className="flex items-center gap-1 mb-1.5">
                    <MapPin size={11} style={{ color: '#9CA3AF' }} />
                    <span className="text-xs" style={{ color: '#6B7280' }}>{hotel.location}</span>
                  </div>
                  <div className="flex items-center gap-1">
                    <Star size={11} className="fill-amber-400 text-amber-400" />
                    <span className="font-semibold" style={{ color: '#1F2933', fontSize: '0.8rem' }}>{hotel.rating}</span>
                    <span className="text-xs" style={{ color: '#9CA3AF' }}>({hotel.reviewCount.toLocaleString()})</span>
                  </div>
                </div>
              </div>

              {/* Price breakdown */}
              <h3 className="font-bold mb-4" style={{ color: '#1F2933', fontSize: '0.9rem' }}>Price summary</h3>
              <div className="space-y-3">
                <div className="flex justify-between" style={{ fontSize: '0.875rem' }}>
                  <span style={{ color: '#374151' }}>${hotel.price} × {nights} night{nights > 1 ? 's' : ''}</span>
                  <span className="font-medium" style={{ color: '#1F2933' }}>${subtotal.toLocaleString()}</span>
                </div>
                <div className="flex justify-between" style={{ fontSize: '0.875rem' }}>
                  <span style={{ color: '#374151' }}>Taxes (12%)</span>
                  <span className="font-medium" style={{ color: '#1F2933' }}>${tax.toLocaleString()}</span>
                </div>
                <div className="flex justify-between" style={{ fontSize: '0.875rem' }}>
                  <span style={{ color: '#374151' }}>Service fee (5%)</span>
                  <span className="font-medium" style={{ color: '#1F2933' }}>${serviceFee.toLocaleString()}</span>
                </div>
                <div className="border-t border-gray-100 pt-3 flex justify-between font-bold">
                  <span style={{ color: '#1F2933' }}>Total</span>
                  <span style={{ color: '#0F4C5C', fontSize: '1.1rem' }}>${total.toLocaleString()}</span>
                </div>
              </div>

              <button
                onClick={handleConfirm}
                disabled={isSubmitting}
                className="w-full py-4 rounded-xl text-white font-bold hover:opacity-90 transition-all active:scale-95 mt-5 flex items-center justify-center gap-2 disabled:opacity-70 disabled:cursor-not-allowed"
                style={{ backgroundColor: '#FF8C42', fontSize: '0.9375rem' }}
              >
                {isSubmitting ? (
                  <>
                    <div className="w-4 h-4 border-2 border-white/30 border-t-white rounded-full animate-spin" />
                    Processing...
                  </>
                ) : (
                  'Confirm Booking'
                )}
              </button>

              <div className="flex items-center justify-center gap-1.5 mt-3" style={{ color: '#9CA3AF', fontSize: '0.8rem' }}>
                <ShieldCheck size={12} style={{ color: '#059669' }} />
                <span>Secure demo booking · No charges made</span>
              </div>

              {/* Cancellation policy */}
              <div className="mt-4 p-3 rounded-xl" style={{ backgroundColor: '#F0FAF7', border: '1px solid #A7F3D0' }}>
                <p className="font-semibold text-green-800 mb-0.5" style={{ fontSize: '0.8rem' }}>✓ Free cancellation</p>
                <p className="text-green-700" style={{ fontSize: '0.75rem' }}>
                  Cancel before check-in for a full refund
                </p>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
