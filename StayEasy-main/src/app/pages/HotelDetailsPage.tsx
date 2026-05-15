import { useState } from 'react';
import { useParams, useSearchParams, useNavigate, Link } from 'react-router';
import {
  Star, MapPin, Heart, Share2, Wifi, Waves, Wind,
  Utensils, Dumbbell, Coffee, Check, ArrowLeft,
  ShieldCheck, Users, Calendar, Award, ChevronLeft, ChevronRight,
  Sparkles
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import { mockReviews } from '../data/hotels';

const amenityIcons: Record<string, React.ReactNode> = {
  WiFi: <Wifi size={15} />,
  Pool: <Waves size={15} />,
  AC: <Wind size={15} />,
  Restaurant: <Utensils size={15} />,
  Gym: <Dumbbell size={15} />,
  Bar: <Coffee size={15} />,
  Spa: <Award size={15} />,
  Breakfast: <Coffee size={15} />,
};

const typeConfig: Record<string, { color: string; bg: string; label: string }> = {
  luxury:   { color: '#7C3AED', bg: '#F5F3FF', label: 'Luxury' },
  beach:    { color: '#0369A1', bg: '#EFF6FF', label: 'Beach' },
  city:     { color: '#047857', bg: '#ECFDF5', label: 'City' },
  mountain: { color: '#B45309', bg: '#FFFBEB', label: 'Mountain' },
  budget:   { color: '#4B5563', bg: '#F9FAFB', label: 'Budget' },
};

export function HotelDetailsPage() {
  const { id } = useParams<{ id: string }>();
  const [searchParams] = useSearchParams();
  const navigate = useNavigate();
  const { getHotelById, savedHotels, toggleSavedHotel } = useApp();

  const hotel = getHotelById(id || '');
  const [activeImage, setActiveImage] = useState(0);
  const isSaved = hotel ? savedHotels.includes(hotel.id) : false;

  const today = new Date().toISOString().split('T')[0];
  const tomorrow = new Date(Date.now() + 86400000).toISOString().split('T')[0];

  const [checkIn, setCheckIn] = useState(searchParams.get('checkIn') || today);
  const [checkOut, setCheckOut] = useState(searchParams.get('checkOut') || tomorrow);
  const [guests, setGuests] = useState(searchParams.get('guests') || '2');

  if (!hotel) {
    return (
      <div className="flex flex-col items-center justify-center min-h-[60vh]">
        <div className="w-16 h-16 rounded-2xl flex items-center justify-center mb-4" style={{ backgroundColor: '#E8F4F7' }}>
          <MapPin size={28} style={{ color: '#0F4C5C' }} />
        </div>
        <h2 className="font-bold mb-2" style={{ color: '#1F2933', fontSize: '1.25rem' }}>Hotel not found</h2>
        <Link to="/search" className="text-sm font-medium mt-2" style={{ color: '#0F4C5C' }}>← Back to search</Link>
      </div>
    );
  }

  const nights = Math.max(1, Math.ceil((new Date(checkOut).getTime() - new Date(checkIn).getTime()) / 86400000));
  const subtotal = hotel.price * nights;
  const tax = Math.round(subtotal * 0.12);
  const total = subtotal + tax;

  const handleBookNow = () => {
    const params = new URLSearchParams({ checkIn, checkOut, guests });
    navigate(`/booking/${hotel.id}?${params.toString()}`);
  };

  const allImages = hotel.images.length >= 3 ? hotel.images : [hotel.image, hotel.image, hotel.image];
  const cfg = typeConfig[hotel.type] || { color: '#0F4C5C', bg: '#E8F4F7', label: 'Hotel' };

  const ratingLabel = hotel.rating >= 4.8 ? 'Exceptional' : hotel.rating >= 4.5 ? 'Excellent' : hotel.rating >= 4.0 ? 'Very Good' : 'Good';

  const prevImage = () => setActiveImage(p => (p - 1 + allImages.length) % allImages.length);
  const nextImage = () => setActiveImage(p => (p + 1) % allImages.length);

  const formatDate = (d: string) => new Date(d + 'T12:00:00').toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });

  return (
    <div style={{ backgroundColor: '#F8FAFC', minHeight: '100vh' }}>
      {/* ── Back + Breadcrumb ── */}
      <div className="max-w-7xl mx-auto px-4 sm:px-6 pt-5 pb-1">
        <button
          onClick={() => navigate(-1)}
          className="inline-flex items-center gap-1.5 text-sm font-medium hover:gap-2 transition-all"
          style={{ color: '#0F4C5C' }}
        >
          <ArrowLeft size={15} />
          Back to results
        </button>
      </div>

      {/* ── Image Gallery ── */}
      <div className="max-w-7xl mx-auto px-4 sm:px-6 py-4">
        <div className="grid grid-cols-4 gap-2 rounded-2xl overflow-hidden" style={{ height: 'clamp(220px, 40vw, 420px)' }}>
          {/* Main image */}
          <div className="col-span-2 sm:col-span-2 lg:col-span-2 relative overflow-hidden group cursor-pointer" onClick={nextImage}>
            <img
              src={allImages[activeImage]}
              alt={hotel.name}
              className="w-full h-full object-cover transition-transform duration-700 group-hover:scale-105"
            />
            <div className="absolute inset-0 bg-gradient-to-t from-black/20 to-transparent" />
            {/* Navigation arrows */}
            <button onClick={e => { e.stopPropagation(); prevImage(); }} className="absolute left-3 top-1/2 -translate-y-1/2 w-9 h-9 rounded-full bg-white/90 hover:bg-white flex items-center justify-center shadow-lg opacity-0 group-hover:opacity-100 transition-opacity">
              <ChevronLeft size={18} style={{ color: '#1F2933' }} />
            </button>
            <button onClick={e => { e.stopPropagation(); nextImage(); }} className="absolute right-3 top-1/2 -translate-y-1/2 w-9 h-9 rounded-full bg-white/90 hover:bg-white flex items-center justify-center shadow-lg opacity-0 group-hover:opacity-100 transition-opacity">
              <ChevronRight size={18} style={{ color: '#1F2933' }} />
            </button>
            {/* Image counter */}
            <div className="absolute bottom-3 left-3 flex items-center gap-1.5 px-2.5 py-1 rounded-full bg-black/50 backdrop-blur-sm">
              {allImages.map((_, i) => (
                <button
                  key={i}
                  onClick={e => { e.stopPropagation(); setActiveImage(i); }}
                  className="rounded-full transition-all"
                  style={{ width: i === activeImage ? '16px' : '6px', height: '6px', backgroundColor: i === activeImage ? '#FF8C42' : 'rgba(255,255,255,0.5)' }}
                />
              ))}
            </div>
          </div>

          {/* Side images */}
          <div className="hidden sm:flex sm:col-span-2 lg:col-span-2 flex-col gap-2">
            {allImages.slice(1, 3).map((img, i) => (
              <div
                key={i}
                className="flex-1 relative overflow-hidden cursor-pointer group"
                onClick={() => setActiveImage(i + 1)}
              >
                <img
                  src={img}
                  alt={`${hotel.name} ${i + 2}`}
                  className="w-full h-full object-cover transition-transform duration-500 group-hover:scale-105"
                />
                {i === 1 && allImages.length > 3 && (
                  <div className="absolute inset-0 bg-black/50 flex items-center justify-center">
                    <span className="text-white font-semibold" style={{ fontSize: '0.875rem' }}>+{allImages.length - 3} photos</span>
                  </div>
                )}
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* ── Main Content ── */}
      <div className="max-w-7xl mx-auto px-4 sm:px-6 pb-16">
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
          {/* Left: Hotel Info */}
          <div className="lg:col-span-2 space-y-5">

            {/* Hotel Header */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6">
              <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-4">
                <div className="flex-1">
                  <div className="flex flex-wrap gap-2 mb-3">
                    <span
                      className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg text-xs font-semibold capitalize"
                      style={{ backgroundColor: cfg.bg, color: cfg.color }}
                    >
                      {hotel.type}
                    </span>
                    <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg text-xs font-medium border border-gray-200 capitalize" style={{ color: '#6B7280' }}>
                      {hotel.propertyType}
                    </span>
                    {hotel.featured && (
                      <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg text-xs font-semibold" style={{ backgroundColor: '#FFFBEB', color: '#B45309' }}>
                        <Sparkles size={10} /> Featured
                      </span>
                    )}
                  </div>
                  <h1 className="mb-2" style={{ color: '#1F2933', fontSize: '1.75rem', fontWeight: 800, lineHeight: '1.2', letterSpacing: '-0.02em' }}>
                    {hotel.name}
                  </h1>
                  <div className="flex items-center gap-1.5" style={{ color: '#6B7280' }}>
                    <MapPin size={14} />
                    <span style={{ fontSize: '0.9rem' }}>{hotel.location}</span>
                  </div>
                </div>

                <div className="flex items-center gap-2 flex-shrink-0">
                  <button
                    onClick={() => toggleSavedHotel(hotel.id)}
                    className="flex items-center gap-1.5 px-3.5 py-2 rounded-xl border transition-all hover:shadow-sm"
                    style={isSaved
                      ? { backgroundColor: '#FEF2F2', borderColor: '#FCA5A5', color: '#EF4444' }
                      : { borderColor: '#E5E7EB', color: '#6B7280' }
                    }
                  >
                    <Heart size={14} className={isSaved ? 'fill-red-500' : ''} />
                    <span className="text-sm font-medium">{isSaved ? 'Saved' : 'Save'}</span>
                  </button>
                  <button className="flex items-center gap-1.5 px-3.5 py-2 rounded-xl border border-gray-200 text-sm font-medium hover:bg-gray-50 transition-colors" style={{ color: '#6B7280' }}>
                    <Share2 size={14} />
                    Share
                  </button>
                </div>
              </div>

              {/* Rating bar */}
              <div className="flex flex-wrap items-center gap-4 mt-5 pt-5 border-t border-gray-100">
                <div className="flex items-center gap-3">
                  <div className="flex items-center gap-1.5 px-3 py-1.5 rounded-xl" style={{ backgroundColor: '#0F4C5C' }}>
                    <Star size={13} className="fill-white text-white" />
                    <span className="text-white font-bold" style={{ fontSize: '0.9rem' }}>{hotel.rating}</span>
                  </div>
                  <div>
                    <p className="font-bold" style={{ color: '#1F2933', fontSize: '0.9rem' }}>{ratingLabel}</p>
                    <p className="text-xs" style={{ color: '#9CA3AF' }}>{hotel.reviewCount.toLocaleString()} verified reviews</p>
                  </div>
                </div>
                <div className="flex items-center gap-1.5 px-3 py-1.5 rounded-xl" style={{ backgroundColor: '#FFFBEB' }}>
                  <span>🔥</span>
                  <span className="text-xs font-semibold" style={{ color: '#B45309' }}>Popular choice</span>
                </div>
              </div>
            </div>

            {/* Description */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6">
              <h2 className="font-bold mb-3" style={{ color: '#1F2933', fontSize: '1.1rem' }}>About this property</h2>
              <p className="leading-relaxed" style={{ color: '#4B5563', fontSize: '0.9375rem', lineHeight: '1.75' }}>
                {hotel.description}
              </p>
            </div>

            {/* Amenities */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6">
              <h2 className="font-bold mb-4" style={{ color: '#1F2933', fontSize: '1.1rem' }}>
                What's included
              </h2>
              <div className="grid grid-cols-2 sm:grid-cols-3 gap-3">
                {hotel.amenities.map(amenity => (
                  <div
                    key={amenity}
                    className="flex items-center gap-2.5 p-3 rounded-xl border border-gray-100 hover:border-gray-200 transition-colors"
                    style={{ backgroundColor: '#F8FAFC' }}
                  >
                    <div
                      className="w-7 h-7 rounded-lg flex items-center justify-center flex-shrink-0"
                      style={{ backgroundColor: '#E8F4F7', color: '#0F4C5C' }}
                    >
                      {amenityIcons[amenity] || <Check size={14} />}
                    </div>
                    <span className="text-sm font-medium" style={{ color: '#374151' }}>{amenity}</span>
                  </div>
                ))}
              </div>
            </div>

            {/* Reviews */}
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6">
              <div className="flex items-center justify-between mb-6">
                <div>
                  <h2 className="font-bold" style={{ color: '#1F2933', fontSize: '1.1rem' }}>Guest Reviews</h2>
                  <p className="text-xs mt-0.5" style={{ color: '#9CA3AF' }}>{hotel.reviewCount.toLocaleString()} verified stays</p>
                </div>
                <div className="text-right">
                  <div className="flex items-center gap-1 justify-end">
                    {Array.from({ length: 5 }).map((_, i) => (
                      <Star key={i} size={14} className={i < Math.floor(hotel.rating) ? 'fill-amber-400 text-amber-400' : 'text-gray-200'} />
                    ))}
                  </div>
                  <p className="font-bold mt-0.5" style={{ color: '#1F2933', fontSize: '1.25rem' }}>{hotel.rating}<span className="text-sm font-normal" style={{ color: '#9CA3AF' }}>/5</span></p>
                </div>
              </div>

              <div className="space-y-5">
                {mockReviews.map(review => (
                  <div key={review.id} className="pb-5 border-b border-gray-50 last:border-0 last:pb-0">
                    <div className="flex items-start gap-3 mb-3">
                      <div
                        className="w-10 h-10 rounded-xl flex items-center justify-center text-sm font-bold text-white flex-shrink-0"
                        style={{ backgroundColor: '#0F4C5C' }}
                      >
                        {review.initials}
                      </div>
                      <div className="flex-1">
                        <div className="flex items-center justify-between">
                          <p className="font-semibold" style={{ color: '#1F2933', fontSize: '0.875rem' }}>{review.name}</p>
                          <span className="text-xs" style={{ color: '#9CA3AF' }}>{review.date}</span>
                        </div>
                        <div className="flex gap-0.5 mt-1">
                          {Array.from({ length: 5 }).map((_, i) => (
                            <Star key={i} size={11} className={i < review.rating ? 'fill-amber-400 text-amber-400' : 'text-gray-200'} />
                          ))}
                        </div>
                      </div>
                    </div>
                    <p className="leading-relaxed" style={{ color: '#4B5563', fontSize: '0.875rem', lineHeight: '1.7' }}>
                      {review.comment}
                    </p>
                  </div>
                ))}
              </div>
            </div>
          </div>

          {/* Right: Booking Widget */}
          <div className="lg:col-span-1">
            <div className="bg-white rounded-2xl border border-gray-100 shadow-lg p-6 sticky top-28">
              {/* Price */}
              <div className="mb-5">
                <div className="flex items-baseline gap-1">
                  <span className="font-black" style={{ color: '#0F4C5C', fontSize: '2rem' }}>${hotel.price}</span>
                  <span style={{ color: '#9CA3AF', fontSize: '0.875rem' }}>/ night</span>
                </div>
                <div className="flex items-center gap-1.5 mt-1">
                  <Star size={12} className="fill-amber-400 text-amber-400" />
                  <span className="font-semibold" style={{ color: '#1F2933', fontSize: '0.875rem' }}>{hotel.rating}</span>
                  <span style={{ color: '#9CA3AF', fontSize: '0.875rem' }}>·</span>
                  <span style={{ color: '#9CA3AF', fontSize: '0.875rem' }}>{hotel.reviewCount.toLocaleString()} reviews</span>
                </div>
              </div>

              {/* Date & Guests */}
              <div className="space-y-2 mb-4">
                <div className="grid grid-cols-2 rounded-xl border border-gray-200 overflow-hidden">
                  <div className="p-3 border-r border-gray-200 hover:bg-gray-50 transition-colors">
                    <label className="block text-xs font-bold mb-1" style={{ color: '#6B7280', letterSpacing: '0.05em' }}>CHECK-IN</label>
                    <input
                      type="date"
                      value={checkIn}
                      min={today}
                      onChange={e => setCheckIn(e.target.value)}
                      className="w-full outline-none font-medium"
                      style={{ color: '#1F2933', fontSize: '0.8rem' }}
                    />
                  </div>
                  <div className="p-3 hover:bg-gray-50 transition-colors">
                    <label className="block text-xs font-bold mb-1" style={{ color: '#6B7280', letterSpacing: '0.05em' }}>CHECK-OUT</label>
                    <input
                      type="date"
                      value={checkOut}
                      min={checkIn}
                      onChange={e => setCheckOut(e.target.value)}
                      className="w-full outline-none font-medium"
                      style={{ color: '#1F2933', fontSize: '0.8rem' }}
                    />
                  </div>
                </div>

                <div className="rounded-xl border border-gray-200 p-3 hover:bg-gray-50 transition-colors">
                  <label className="block text-xs font-bold mb-1" style={{ color: '#6B7280', letterSpacing: '0.05em' }}>GUESTS</label>
                  <div className="flex items-center gap-2">
                    <Users size={14} style={{ color: '#0F4C5C' }} />
                    <select
                      value={guests}
                      onChange={e => setGuests(e.target.value)}
                      className="flex-1 outline-none bg-transparent font-medium"
                      style={{ color: '#1F2933', fontSize: '0.875rem' }}
                    >
                      {[1,2,3,4,5,6].map(n => <option key={n} value={n}>{n} {n===1?'Guest':'Guests'}</option>)}
                    </select>
                  </div>
                </div>
              </div>

              {/* Price Breakdown */}
              <div className="rounded-xl p-4 mb-4 space-y-2.5" style={{ backgroundColor: '#F8FAFC', border: '1px solid #F1F5F9' }}>
                <div className="flex justify-between" style={{ color: '#374151', fontSize: '0.875rem' }}>
                  <span>${hotel.price} × {nights} night{nights > 1 ? 's' : ''}</span>
                  <span className="font-medium">${subtotal.toLocaleString()}</span>
                </div>
                <div className="flex justify-between" style={{ color: '#374151', fontSize: '0.875rem' }}>
                  <span>Taxes & fees (12%)</span>
                  <span className="font-medium">${tax.toLocaleString()}</span>
                </div>
                <div className="border-t border-gray-200 pt-2.5 flex justify-between font-bold" style={{ color: '#1F2933' }}>
                  <span>Total</span>
                  <span style={{ color: '#0F4C5C', fontSize: '1.05rem' }}>${total.toLocaleString()}</span>
                </div>
              </div>

              <button
                onClick={handleBookNow}
                className="w-full py-4 rounded-xl text-white font-bold hover:opacity-90 transition-all active:scale-95 mb-3"
                style={{ backgroundColor: '#FF8C42', fontSize: '0.9375rem' }}
              >
                Reserve Now →
              </button>

              <p className="text-center" style={{ color: '#9CA3AF', fontSize: '0.8rem' }}>You won't be charged yet</p>

              <div className="flex items-center justify-center gap-1.5 mt-3" style={{ color: '#9CA3AF', fontSize: '0.8rem' }}>
                <ShieldCheck size={12} style={{ color: '#059669' }} />
                <span>Free cancellation · Demo booking only</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
