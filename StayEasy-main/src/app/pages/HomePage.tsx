import { useState } from 'react';
import { useNavigate, Link } from 'react-router';
import {
  Star, ArrowRight,
  Sparkles, Shield, Clock, TrendingUp,
  Waves, Building2, Mountain, DollarSign, Crown,
  ChevronRight,
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import { HotelCard } from '../components/HotelCard';
import { SearchBar } from '../components/SearchBar';

const categories = [
  { id: 'budget',   label: 'Budget',   icon: DollarSign, desc: 'Great value stays',    color: '#4B5563', bg: '#F9FAFB', border: '#E5E7EB' },
  { id: 'luxury',   label: 'Luxury',   icon: Crown,      desc: 'Premium experiences',  color: '#7C3AED', bg: '#F5F3FF', border: '#DDD6FE' },
  { id: 'beach',    label: 'Beach',    icon: Waves,      desc: 'Coastal escapes',       color: '#0369A1', bg: '#EFF6FF', border: '#BFDBFE' },
  { id: 'city',     label: 'City',     icon: Building2,  desc: 'Urban adventures',      color: '#047857', bg: '#ECFDF5', border: '#A7F3D0' },
  { id: 'mountain', label: 'Mountain', icon: Mountain,   desc: 'Alpine retreats',       color: '#B45309', bg: '#FFFBEB', border: '#FDE68A' },
];

const whyUs = [
  { icon: Shield,     title: 'Secure Booking',        desc: 'Bank-level encryption and trusted payment partners protect every transaction.' },
  { icon: Clock,      title: 'Instant Confirmation',  desc: 'Get immediate booking confirmation with real-time availability checks.' },
  { icon: TrendingUp, title: 'Best Price Guarantee',  desc: 'We match any lower price found within 24 hours of your booking.' },
  { icon: Sparkles,   title: 'Curated Selection',     desc: 'Every property is verified and quality-reviewed by our expert team.' },
];

const destinations = [
  { name: 'Maldives',    tag: 'Tropical Paradise',  img: 'https://images.unsplash.com/photo-1765978372751-aa89dc6d30e5?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=600' },
  { name: 'Bali',        tag: 'Cultural Escape',     img: 'https://images.unsplash.com/photo-1776761420553-6d3df7b8d28f?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=600' },
  { name: 'Paris',       tag: 'City of Light',       img: 'https://images.unsplash.com/photo-1776763019146-c1d386b81e27?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=600' },
  { name: 'Tokyo',       tag: 'Modern Metropolis',   img: 'https://images.unsplash.com/photo-1761209615187-2f4de047309b?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=600' },
  { name: 'Switzerland', tag: 'Alpine Splendor',     img: 'https://images.unsplash.com/photo-1758905041300-189e736fc9f9?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=600' },
];

export function HomePage() {
  const { hotels } = useApp();
  const navigate = useNavigate();

  const featured = hotels.filter(h => h.featured).slice(0, 6);

  const handleSearch = (params: {
    destination: string;
    checkIn: string;
    checkOut: string;
    guests: number;
    rooms: number;
  }) => {
    const p = new URLSearchParams({
      destination: params.destination,
      checkIn: params.checkIn,
      checkOut: params.checkOut,
      guests: String(params.guests),
      rooms: String(params.rooms),
    });
    navigate(`/search?${p.toString()}`);
  };

  const handleCategoryClick = (categoryId: string) => {
    navigate(`/search?type=${categoryId}`);
  };

  const handleDestinationClick = (dest: string) => {
    navigate(`/search?destination=${encodeURIComponent(dest)}`);
  };

  return (
    <div>
      {/* ── Hero Section ── */}
      <section className="relative overflow-hidden" style={{ background: 'linear-gradient(135deg, #0c3d4a 0%, #0F4C5C 45%, #155e74 100%)' }}>
        {/* Background decorations */}
        <div className="absolute inset-0 overflow-hidden pointer-events-none">
          <div className="absolute -top-24 -right-24 w-96 h-96 rounded-full opacity-10" style={{ backgroundColor: '#FF8C42', filter: 'blur(60px)' }} />
          <div className="absolute -bottom-16 -left-16 w-80 h-80 rounded-full opacity-10" style={{ backgroundColor: '#FF8C42', filter: 'blur(60px)' }} />
          <div className="absolute top-1/2 right-1/4 w-64 h-64 rounded-full opacity-5" style={{ backgroundColor: 'white', filter: 'blur(40px)' }} />
        </div>

        <div className="max-w-7xl mx-auto px-4 sm:px-6 py-20 md:py-28 relative">
          <div className="max-w-5xl">
            {/* Label */}
            <div className="max-w-4xl">
              <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full mb-6" style={{ backgroundColor: 'rgba(255,255,255,0.1)', border: '1px solid rgba(255,255,255,0.18)' }}>
                <Sparkles size={13} style={{ color: '#FF8C42' }} />
                <span className="text-sm font-medium" style={{ color: 'rgba(255,255,255,0.85)' }}>AI-Powered Travel Planning Platform</span>
              </div>

              <h1 className="text-white mb-5" style={{ fontSize: 'clamp(2.25rem, 5vw, 3.5rem)', fontWeight: 800, lineHeight: '1.1', letterSpacing: '-0.02em' }}>
                Find Your{' '}
                <span style={{ color: '#FF8C42' }}>Perfect</span>
                <br />Stay, Anywhere
              </h1>

              <p className="mb-10 leading-relaxed" style={{ color: 'rgba(255,255,255,0.65)', fontSize: '1.125rem', maxWidth: '36rem' }}>
                Discover handpicked hotels at the best prices — from luxury overwater villas to stylish city escapes.
              </p>
            </div>

            {/* ── Search Bar ── */}
            <SearchBar onSearch={handleSearch} />

            {/* Quick stats */}
            <div className="flex flex-wrap gap-6 mt-8">
              {[
                { label: '10,000+ Hotels' },
                { label: '190+ Countries' },
                { label: '4.8★ Avg Rating' },
                { label: '2M+ Happy Guests' },
              ].map(stat => (
                <div key={stat.label} className="flex items-center gap-2">
                  <div className="w-1.5 h-1.5 rounded-full flex-shrink-0" style={{ backgroundColor: '#FF8C42' }} />
                  <span style={{ color: 'rgba(255,255,255,0.55)', fontSize: '0.875rem' }}>{stat.label}</span>
                </div>
              ))}
            </div>
          </div>
        </div>
      </section>

      {/* ── Popular Destinations ── */}
      <section className="max-w-7xl mx-auto px-4 sm:px-6 py-14">
        <div className="flex items-end justify-between mb-7">
          <div>
            <p className="text-xs font-semibold uppercase tracking-widest mb-2" style={{ color: '#FF8C42' }}>Popular right now</p>
            <h2 style={{ color: '#1F2933', fontSize: '1.5rem', fontWeight: 700, lineHeight: '1.3' }}>Top Destinations</h2>
          </div>
          <Link to="/search" className="flex items-center gap-1 text-sm font-medium transition-opacity hover:opacity-70" style={{ color: '#0F4C5C' }}>
            All destinations <ChevronRight size={16} />
          </Link>
        </div>

        <div className="flex gap-4 overflow-x-auto pb-2 -mx-1 px-1" style={{ scrollbarWidth: 'none' }}>
          {destinations.map(dest => (
            <button
              key={dest.name}
              onClick={() => handleDestinationClick(dest.name)}
              className="group flex-shrink-0 relative rounded-2xl overflow-hidden hover:shadow-xl transition-all duration-300"
              style={{ width: '200px', height: '260px' }}
            >
              <img src={dest.img} alt={dest.name} className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-700" />
              <div className="absolute inset-0 bg-gradient-to-t from-black/70 via-black/20 to-transparent" />
              <div className="absolute bottom-0 left-0 right-0 p-4 text-left">
                <p className="text-white font-bold" style={{ fontSize: '1rem' }}>{dest.name}</p>
                <p className="text-white/70 text-xs mt-0.5">{dest.tag}</p>
              </div>
            </button>
          ))}
        </div>
      </section>

      {/* ── Browse by Category ── */}
      <section className="py-14" style={{ backgroundColor: 'white', borderTop: '1px solid #F1F5F9', borderBottom: '1px solid #F1F5F9' }}>
        <div className="max-w-7xl mx-auto px-4 sm:px-6">
          <div className="text-center mb-10">
            <p className="text-xs font-semibold uppercase tracking-widest mb-2" style={{ color: '#FF8C42' }}>Browse by type</p>
            <h2 style={{ color: '#1F2933', fontSize: '1.5rem', fontWeight: 700 }}>Find Your Perfect Stay</h2>
          </div>

          <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-4">
            {categories.map(cat => {
              const Icon = cat.icon;
              const count = hotels.filter(h => h.type === cat.id).length;
              return (
                <button
                  key={cat.id}
                  onClick={() => handleCategoryClick(cat.id)}
                  className="group p-5 rounded-2xl text-left transition-all duration-200 hover:-translate-y-1 hover:shadow-lg"
                  style={{ backgroundColor: cat.bg, border: `1px solid ${cat.border}` }}
                >
                  <div
                    className="w-11 h-11 rounded-xl flex items-center justify-center mb-4 transition-transform duration-200 group-hover:scale-110"
                    style={{ backgroundColor: `${cat.color}18` }}
                  >
                    <Icon size={21} style={{ color: cat.color }} />
                  </div>
                  <p className="font-bold mb-0.5" style={{ color: '#1F2933', fontSize: '0.9rem' }}>{cat.label}</p>
                  <p className="text-xs mb-1" style={{ color: cat.color, fontWeight: 600 }}>{count} properties</p>
                  <p className="text-xs leading-snug" style={{ color: '#9CA3AF' }}>{cat.desc}</p>
                </button>
              );
            })}
          </div>
        </div>
      </section>

      {/* ── Featured Hotels ── */}
      <section className="max-w-7xl mx-auto px-4 sm:px-6 py-14">
        <div className="flex items-end justify-between mb-8">
          <div>
            <p className="text-xs font-semibold uppercase tracking-widest mb-2" style={{ color: '#FF8C42' }}>Handpicked for you</p>
            <h2 style={{ color: '#1F2933', fontSize: '1.5rem', fontWeight: 700 }}>Featured Stays</h2>
            <p className="mt-1" style={{ color: '#6B7280', fontSize: '0.9rem' }}>Loved by travelers worldwide</p>
          </div>
          <Link
            to="/search"
            className="flex items-center gap-1.5 text-sm font-semibold hover:opacity-75 transition-opacity"
            style={{ color: '#0F4C5C' }}
          >
            View all <ArrowRight size={15} />
          </Link>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
          {featured.map(hotel => (
            <HotelCard key={hotel.id} hotel={hotel} />
          ))}
        </div>
      </section>

      {/* ── Why StayEasy ── */}
      <section className="py-16" style={{ backgroundColor: '#F8FAFC', borderTop: '1px solid #F1F5F9' }}>
        <div className="max-w-7xl mx-auto px-4 sm:px-6">
          <div className="text-center mb-12">
            <p className="text-xs font-semibold uppercase tracking-widest mb-2" style={{ color: '#FF8C42' }}>Why us</p>
            <h2 style={{ color: '#1F2933', fontSize: '1.5rem', fontWeight: 700 }}>Built for Modern Travelers</h2>
            <p className="mt-2" style={{ color: '#6B7280', fontSize: '0.9rem' }}>Fast, reliable, and completely transparent</p>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-5">
            {whyUs.map((item, i) => {
              const Icon = item.icon;
              return (
                <div
                  key={item.title}
                  className="bg-white p-6 rounded-2xl border border-gray-100 hover:shadow-md transition-all duration-200 group"
                >
                  <div
                    className="w-12 h-12 rounded-xl flex items-center justify-center mb-4 transition-transform duration-200 group-hover:scale-105"
                    style={{ backgroundColor: '#E8F4F7' }}
                  >
                    <Icon size={22} style={{ color: '#0F4C5C' }} />
                  </div>
                  <h3 className="font-bold mb-2" style={{ color: '#1F2933', fontSize: '0.95rem' }}>{item.title}</h3>
                  <p className="leading-relaxed" style={{ color: '#6B7280', fontSize: '0.875rem' }}>{item.desc}</p>
                </div>
              );
            })}
          </div>
        </div>
      </section>

      {/* ── CTA Banner ── */}
      <section className="max-w-7xl mx-auto px-4 sm:px-6 py-14">
        <div
          className="relative rounded-3xl overflow-hidden p-8 md:p-12"
          style={{ background: 'linear-gradient(135deg, #0c3d4a 0%, #0F4C5C 50%, #1a6b7f 100%)' }}
        >
          {/* Decoration */}
          <div className="absolute top-0 right-0 w-80 h-80 rounded-full opacity-10 -translate-y-1/2 translate-x-1/3" style={{ backgroundColor: '#FF8C42', filter: 'blur(50px)' }} />

          <div className="relative flex flex-col md:flex-row items-start md:items-center justify-between gap-8">
            <div>
              <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full mb-4" style={{ backgroundColor: 'rgba(255,255,255,0.12)', border: '1px solid rgba(255,255,255,0.15)' }}>
                <Star size={11} className="fill-amber-400 text-amber-400" />
                <span className="text-xs font-medium" style={{ color: 'rgba(255,255,255,0.8)' }}>4.8 average rating across all properties</span>
              </div>
              <h2 className="text-white mb-2" style={{ fontSize: '1.75rem', fontWeight: 800, lineHeight: '1.2' }}>
                Ready to Explore the World?
              </h2>
              <p style={{ color: 'rgba(255,255,255,0.65)', fontSize: '1rem' }}>
                Over 10,000 hotels in 190+ countries waiting to be discovered.
              </p>
            </div>

            <div className="flex flex-col sm:flex-row gap-3 flex-shrink-0">
              <Link
                to="/search"
                className="px-7 py-3.5 rounded-xl text-white font-semibold hover:opacity-90 transition-all active:scale-95 text-center"
                style={{ backgroundColor: '#FF8C42', fontSize: '0.9rem' }}
              >
                Explore Hotels
              </Link>
              <Link
                to="/admin"
                className="px-7 py-3.5 rounded-xl font-semibold transition-all hover:bg-white/15 text-center"
                style={{ backgroundColor: 'rgba(255,255,255,0.1)', border: '1px solid rgba(255,255,255,0.25)', color: 'white', fontSize: '0.9rem' }}
              >
                View API Demo
              </Link>
            </div>
          </div>
        </div>
      </section>
    </div>
  );
}