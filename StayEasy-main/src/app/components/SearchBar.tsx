import { useState, useRef, useEffect } from 'react';
import { MapPin, Calendar, Users, Search, ChevronDown, Plus, Minus } from 'lucide-react';

interface SearchBarProps {
  initialDestination?: string;
  initialCheckIn?: string;
  initialCheckOut?: string;
  initialGuests?: number;
  initialRooms?: number;
  onSearch: (params: {
    destination: string;
    checkIn: string;
    checkOut: string;
    guests: number;
    rooms: number;
  }) => void;
  compact?: boolean;
}

function formatDate(dateStr: string) {
  if (!dateStr) return { day: '--', weekday: '---', full: '' };
  const d = new Date(dateStr + 'T00:00:00');
  const day = d.toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' });
  const weekday = d.toLocaleDateString('en-GB', { weekday: 'short' });
  return { day, weekday, full: day };
}

function getTodayStr() {
  return new Date().toISOString().split('T')[0];
}

function getTomorrowStr() {
  return new Date(Date.now() + 86400000).toISOString().split('T')[0];
}

function counterItem(
  label: string,
  sublabel: string,
  value: number,
  min: number,
  max: number,
  setter: React.Dispatch<React.SetStateAction<number>>,
) {
  return (
    <div className="flex items-center justify-between py-3 border-b border-gray-100 last:border-b-0">
      <div>
        <p className="text-sm font-semibold" style={{ color: '#1F2933' }}>{label}</p>
        <p className="text-xs" style={{ color: '#9CA3AF' }}>{sublabel}</p>
      </div>
      <div className="flex items-center gap-3">
        <button
          type="button"
          onClick={() => setter(v => Math.max(min, v - 1))}
          disabled={value <= min}
          className="w-7 h-7 rounded-full border flex items-center justify-center transition-colors hover:border-gray-400 disabled:opacity-30"
          style={{ borderColor: '#E5E7EB' }}
        >
          <Minus size={13} style={{ color: '#374151' }} />
        </button>
        <span className="w-4 text-center font-bold" style={{ color: '#1F2933', fontSize: '0.9rem' }}>{value}</span>
        <button
          type="button"
          onClick={() => setter(v => Math.min(max, v + 1))}
          disabled={value >= max}
          className="w-7 h-7 rounded-full border flex items-center justify-center transition-colors hover:border-gray-400 disabled:opacity-30"
          style={{ borderColor: '#E5E7EB' }}
        >
          <Plus size={13} style={{ color: '#374151' }} />
        </button>
      </div>
    </div>
  );
}

export function SearchBar({
  initialDestination = '',
  initialCheckIn,
  initialCheckOut,
  initialGuests = 2,
  initialRooms = 1,
  onSearch,
  compact = false,
}: SearchBarProps) {
  const today = getTodayStr();
  const tomorrow = getTomorrowStr();

  const [destination, setDestination] = useState(initialDestination);
  const [checkIn, setCheckIn] = useState(initialCheckIn || today);
  const [checkOut, setCheckOut] = useState(initialCheckOut || tomorrow);
  const [guests, setGuests] = useState(initialGuests);
  const [rooms, setRooms] = useState(initialRooms);
  const [guestOpen, setGuestOpen] = useState(false);

  const checkInRef = useRef<HTMLInputElement>(null);
  const checkOutRef = useRef<HTMLInputElement>(null);
  const guestPanelRef = useRef<HTMLDivElement>(null);

  const checkInFmt = formatDate(checkIn);
  const checkOutFmt = formatDate(checkOut);

  // Sync when initial values change (e.g. from URL params)
  useEffect(() => { setDestination(initialDestination); }, [initialDestination]);
  useEffect(() => { if (initialCheckIn) setCheckIn(initialCheckIn); }, [initialCheckIn]);
  useEffect(() => { if (initialCheckOut) setCheckOut(initialCheckOut); }, [initialCheckOut]);
  useEffect(() => { setGuests(initialGuests); }, [initialGuests]);
  useEffect(() => { setRooms(initialRooms); }, [initialRooms]);

  // Close guest panel on outside click
  useEffect(() => {
    const handler = (e: MouseEvent) => {
      if (guestPanelRef.current && !guestPanelRef.current.contains(e.target as Node)) {
        setGuestOpen(false);
      }
    };
    if (guestOpen) document.addEventListener('mousedown', handler);
    return () => document.removeEventListener('mousedown', handler);
  }, [guestOpen]);

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    onSearch({ destination, checkIn, checkOut, guests, rooms });
  };

  // ── Compact mode (sticky header) ──────────────────────────────────────────
  if (compact) {
    return (
      <form onSubmit={handleSubmit} className="flex flex-wrap items-center gap-2 w-full">
        {/* Destination */}
        <div className="flex items-center gap-2 flex-1 min-w-[140px] border border-gray-200 rounded-lg px-3 py-2 bg-white hover:border-gray-300 focus-within:border-[#0F4C5C] transition-colors">
          <MapPin size={14} style={{ color: '#0F4C5C' }} className="flex-shrink-0" />
          <input
            value={destination}
            onChange={e => setDestination(e.target.value)}
            placeholder="Destination"
            className="flex-1 min-w-0 outline-none text-sm"
            style={{ color: '#1F2933' }}
          />
        </div>

        {/* Check-in */}
        <div
          className="flex items-center gap-2 border border-gray-200 rounded-lg px-3 py-2 bg-white hover:border-gray-300 cursor-pointer transition-colors relative"
          onClick={() => checkInRef.current?.showPicker?.()}
        >
          <Calendar size={14} style={{ color: '#FF8C42' }} />
          <div>
            <span className="text-sm font-semibold" style={{ color: '#1F2933' }}>
              {checkIn ? checkInFmt.day : 'Check-in'}
            </span>
            {checkIn && <span className="text-xs ml-1.5" style={{ color: '#9CA3AF' }}>{checkInFmt.weekday}</span>}
          </div>
          <input
            ref={checkInRef}
            type="date"
            value={checkIn}
            min={today}
            onChange={e => {
              setCheckIn(e.target.value);
              if (e.target.value >= checkOut) {
                const next = new Date(e.target.value + 'T00:00:00');
                next.setDate(next.getDate() + 1);
                setCheckOut(next.toISOString().split('T')[0]);
              }
            }}
            className="absolute inset-0 opacity-0 cursor-pointer w-full h-full"
          />
        </div>

        {/* Check-out */}
        <div
          className="flex items-center gap-2 border border-gray-200 rounded-lg px-3 py-2 bg-white hover:border-gray-300 cursor-pointer transition-colors relative"
          onClick={() => checkOutRef.current?.showPicker?.()}
        >
          <Calendar size={14} style={{ color: '#FF8C42' }} />
          <div>
            <span className="text-sm font-semibold" style={{ color: '#1F2933' }}>
              {checkOut ? checkOutFmt.day : 'Check-out'}
            </span>
            {checkOut && <span className="text-xs ml-1.5" style={{ color: '#9CA3AF' }}>{checkOutFmt.weekday}</span>}
          </div>
          <input
            ref={checkOutRef}
            type="date"
            value={checkOut}
            min={checkIn || today}
            onChange={e => setCheckOut(e.target.value)}
            className="absolute inset-0 opacity-0 cursor-pointer w-full h-full"
          />
        </div>

        {/* Guests */}
        <div className="relative" ref={guestPanelRef}>
          <button
            type="button"
            onClick={() => setGuestOpen(g => !g)}
            className="flex items-center gap-2 border border-gray-200 rounded-lg px-3 py-2 bg-white hover:border-gray-300 transition-colors"
            style={{ whiteSpace: 'nowrap' }}
          >
            <Users size={14} style={{ color: '#0F4C5C' }} />
            <span className="text-sm font-semibold" style={{ color: '#1F2933' }}>
              {guests} {guests === 1 ? 'Guest' : 'Guests'}, {rooms} {rooms === 1 ? 'Room' : 'Rooms'}
            </span>
            <ChevronDown size={12} style={{ color: '#9CA3AF', transform: guestOpen ? 'rotate(180deg)' : 'none', transition: 'transform 0.2s' }} />
          </button>
          {guestOpen && (
            <div
              className="absolute z-50 top-full mt-2 right-0"
              style={{
                backgroundColor: 'white',
                borderRadius: '12px',
                boxShadow: '0 12px 40px rgba(0,0,0,0.15)',
                border: '1px solid #F1F5F9',
                padding: '16px 20px',
                minWidth: '220px',
              }}
            >
              {counterItem('Adults', 'Ages 13+', guests, 1, 16, setGuests)}
              {counterItem('Rooms', 'Number of rooms', rooms, 1, 8, setRooms)}
              <button
                type="button"
                onClick={() => setGuestOpen(false)}
                className="w-full mt-4 py-2 rounded-lg text-sm font-semibold transition-opacity hover:opacity-80"
                style={{ backgroundColor: '#0F4C5C', color: 'white' }}
              >
                Done
              </button>
            </div>
          )}
        </div>

        {/* Search */}
        <button
          type="submit"
          className="flex items-center gap-2 px-4 py-2 rounded-lg text-white text-sm font-semibold hover:opacity-90 transition-all active:scale-95"
          style={{ backgroundColor: '#FF8C42', whiteSpace: 'nowrap' }}
        >
          <Search size={14} />
          Search
        </button>
      </form>
    );
  }

  // ── Full mode (hero) ──────────────────────────────────────────────────────
  return (
    <form onSubmit={handleSubmit} className="w-full">
      {/* Main Card */}
      <div
        className="w-full"
        style={{
          backgroundColor: 'rgba(255, 255, 255, 0.85)',
          backdropFilter: 'blur(12px)',
          WebkitBackdropFilter: 'blur(12px)',
          borderRadius: '14px',
          boxShadow: '0px 8px 20px rgba(0, 0, 0, 0.15)',
          border: '1px solid rgba(255, 255, 255, 0.3)',
          overflow: 'hidden',
        }}
      >
        <div className="flex flex-col lg:flex-row">
          {/* ── Destination ── */}
          <div
            className="group flex items-center gap-3 flex-1 px-5 py-3 transition-colors duration-150 cursor-text"
            style={{ borderRight: 'none' }}
            onClick={() => {
              const el = document.getElementById('sb-destination');
              if (el) (el as HTMLInputElement).focus();
            }}
          >
            <div
              className="flex-shrink-0 w-9 h-9 rounded-lg flex items-center justify-center"
              style={{ backgroundColor: '#E8F4F7' }}
            >
              <MapPin size={17} style={{ color: '#0F4C5C' }} />
            </div>
            <div className="flex-1 min-w-0">
              <label
                htmlFor="sb-destination"
                className="block cursor-pointer"
                style={{ color: '#9CA3AF', fontSize: '11px', fontWeight: 600, letterSpacing: '0.07em', textTransform: 'uppercase', marginBottom: '3px' }}
              >
                Destination
              </label>
              <input
                id="sb-destination"
                type="text"
                placeholder="e.g. Colombo, Kandy, Galle"
                value={destination}
                onChange={e => setDestination(e.target.value)}
                className="w-full outline-none bg-transparent"
                style={{
                  color: destination ? '#1F2933' : '#9CA3AF',
                  fontWeight: destination ? 700 : 400,
                  fontSize: '0.9rem',
                  caretColor: '#0F4C5C',
                }}
              />
            </div>
          </div>

          {/* Divider */}
          <div className="hidden lg:block self-stretch" style={{ width: '1px', backgroundColor: '#E5E7EB', margin: '10px 0' }} />
          <div className="lg:hidden" style={{ height: '1px', backgroundColor: '#E5E7EB', margin: '0 16px' }} />

          {/* ── Check-in ── */}
          <div
            className="group flex items-center gap-3 px-5 py-3 transition-colors duration-150 cursor-pointer flex-1"
            onClick={() => checkInRef.current?.showPicker?.()}
          >
            <div
              className="flex-shrink-0 w-9 h-9 rounded-lg flex items-center justify-center"
              style={{ backgroundColor: '#FFF4EC' }}
            >
              <Calendar size={17} style={{ color: '#FF8C42' }} />
            </div>
            <div className="flex-1 min-w-0 relative">
              <p style={{ color: '#9CA3AF', fontSize: '11px', fontWeight: 600, letterSpacing: '0.07em', textTransform: 'uppercase', marginBottom: '3px' }}>
                Check-in
              </p>
              <p style={{ color: '#1F2933', fontWeight: 700, fontSize: '0.9rem', whiteSpace: 'nowrap' }}>
                {checkIn ? checkInFmt.day : 'Select date'}
              </p>
              {checkIn && (
                <p style={{ color: '#9CA3AF', fontSize: '11px', marginTop: '1px' }}>{checkInFmt.weekday}</p>
              )}
              <input
                ref={checkInRef}
                type="date"
                value={checkIn}
                min={today}
                onChange={e => {
                  setCheckIn(e.target.value);
                  if (e.target.value >= checkOut) {
                    const next = new Date(e.target.value + 'T00:00:00');
                    next.setDate(next.getDate() + 1);
                    setCheckOut(next.toISOString().split('T')[0]);
                  }
                }}
                className="absolute inset-0 opacity-0 cursor-pointer"
                style={{ width: '100%', height: '100%' }}
              />
            </div>
          </div>

          {/* Divider */}
          <div className="hidden lg:block self-stretch" style={{ width: '1px', backgroundColor: '#E5E7EB', margin: '10px 0' }} />
          <div className="lg:hidden" style={{ height: '1px', backgroundColor: '#E5E7EB', margin: '0 16px' }} />

          {/* ── Check-out ── */}
          <div
            className="group flex items-center gap-3 px-5 py-3 transition-colors duration-150 cursor-pointer flex-1"
            onClick={() => checkOutRef.current?.showPicker?.()}
          >
            <div
              className="flex-shrink-0 w-9 h-9 rounded-lg flex items-center justify-center"
              style={{ backgroundColor: '#FFF4EC' }}
            >
              <Calendar size={17} style={{ color: '#FF8C42' }} />
            </div>
            <div className="flex-1 min-w-0 relative">
              <p style={{ color: '#9CA3AF', fontSize: '11px', fontWeight: 600, letterSpacing: '0.07em', textTransform: 'uppercase', marginBottom: '3px' }}>
                Check-out
              </p>
              <p style={{ color: '#1F2933', fontWeight: 700, fontSize: '0.9rem', whiteSpace: 'nowrap' }}>
                {checkOut ? checkOutFmt.day : 'Select date'}
              </p>
              {checkOut && (
                <p style={{ color: '#9CA3AF', fontSize: '11px', marginTop: '1px' }}>{checkOutFmt.weekday}</p>
              )}
              <input
                ref={checkOutRef}
                type="date"
                value={checkOut}
                min={checkIn || today}
                onChange={e => setCheckOut(e.target.value)}
                className="absolute inset-0 opacity-0 cursor-pointer"
                style={{ width: '100%', height: '100%' }}
              />
            </div>
          </div>

          {/* Divider */}
          <div className="hidden lg:block self-stretch" style={{ width: '1px', backgroundColor: '#E5E7EB', margin: '10px 0' }} />
          <div className="lg:hidden" style={{ height: '1px', backgroundColor: '#E5E7EB', margin: '0 16px' }} />

          {/* ── Guests & Rooms ── */}
          <div className="relative flex-1" ref={guestPanelRef}>
            <button
              type="button"
              className="w-full flex items-center gap-3 px-5 py-3 transition-colors duration-150"
              onClick={() => setGuestOpen(g => !g)}
              style={{ background: 'none', border: 'none', textAlign: 'left', cursor: 'pointer' }}
            >
              <div
                className="flex-shrink-0 w-9 h-9 rounded-lg flex items-center justify-center"
                style={{ backgroundColor: '#E8F4F7' }}
              >
                <Users size={17} style={{ color: '#0F4C5C' }} />
              </div>
              <div className="flex-1 min-w-0">
                <p style={{ color: '#9CA3AF', fontSize: '11px', fontWeight: 600, letterSpacing: '0.07em', textTransform: 'uppercase', marginBottom: '3px' }}>
                  Guests &amp; Rooms
                </p>
                <p style={{ color: '#1F2933', fontWeight: 700, fontSize: '0.9rem', whiteSpace: 'nowrap' }}>
                  {guests} {guests === 1 ? 'Guest' : 'Guests'}, {rooms} {rooms === 1 ? 'Room' : 'Rooms'}
                </p>
                <p style={{ color: '#9CA3AF', fontSize: '11px', marginTop: '1px' }}>Tap to edit</p>
              </div>
              <ChevronDown
                size={15}
                style={{
                  color: '#9CA3AF',
                  transform: guestOpen ? 'rotate(180deg)' : 'rotate(0deg)',
                  transition: 'transform 0.2s ease',
                  flexShrink: 0,
                }}
              />
            </button>

            {/* Guest dropdown panel */}
            {guestOpen && (
              <div
                className="absolute z-50 top-full mt-2 left-0"
                style={{
                  backgroundColor: 'white',
                  borderRadius: '12px',
                  boxShadow: '0 12px 40px rgba(0,0,0,0.15), 0 2px 8px rgba(0,0,0,0.06)',
                  border: '1px solid #F1F5F9',
                  padding: '16px 20px',
                  minWidth: '240px',
                }}
              >
                {counterItem('Adults', 'Ages 13+', guests, 1, 16, setGuests)}
                <div style={{ borderBottom: 'none' }}>
                  {counterItem('Rooms', 'Number of rooms', rooms, 1, 8, setRooms)}
                </div>
                <button
                  type="button"
                  onClick={() => setGuestOpen(false)}
                  className="w-full mt-4 py-2 rounded-lg text-sm font-semibold transition-opacity hover:opacity-80"
                  style={{ backgroundColor: '#0F4C5C', color: 'white' }}
                >
                  Done
                </button>
              </div>
            )}
          </div>

          {/* ── Search Button ── */}
          <div className="flex items-center justify-center px-4 py-3">
            <button
              type="submit"
              className="flex items-center justify-center gap-2.5 text-white font-semibold transition-all duration-200 hover:brightness-110 active:scale-95"
              style={{
                backgroundColor: '#FF8C42',
                paddingLeft: '28px',
                paddingRight: '28px',
                paddingTop: '13px',
                paddingBottom: '13px',
                fontSize: '0.925rem',
                whiteSpace: 'nowrap',
                borderRadius: '10px',
                boxShadow: '0 4px 14px rgba(255,140,66,0.4)',
              }}
            >
              <Search size={17} strokeWidth={2.5} />
              <span>Search Hotels</span>
            </button>
          </div>
        </div>
      </div>

      {/* Helper text */}
      <div className="flex items-center justify-center gap-2 mt-3.5 flex-wrap">
        {['Best Price Guarantee', 'Free Cancellation', 'No Booking Fees'].map((item, i) => (
          <span key={item} className="flex items-center gap-2">
            {i > 0 && <span style={{ color: 'rgba(255,255,255,0.3)', fontSize: '10px' }}>•</span>}
            <span style={{ color: 'rgba(255,255,255,0.6)', fontSize: '0.8rem', fontWeight: 500 }}>
              {item}
            </span>
          </span>
        ))}
      </div>
    </form>
  );
}