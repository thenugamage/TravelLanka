import { useState, useMemo } from 'react';
import { useSearchParams } from 'react-router';
import {
  SlidersHorizontal, X, Star, ChevronDown,
  ArrowUpDown, Filter, TrendingDown, Search
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import { HotelCard } from '../components/HotelCard';
import { SearchBar } from '../components/SearchBar';

const allAmenities = ['WiFi', 'Pool', 'Spa', 'Restaurant', 'Gym', 'AC', 'Parking', 'Bar', 'Beach Access'];
const propertyTypes = [
  { value: 'hotel', label: 'Hotel' },
  { value: 'resort', label: 'Resort' },
  { value: 'villa', label: 'Villa' },
  { value: 'hostel', label: 'Hostel' },
];
const hotelTypes = [
  { value: 'luxury', label: 'Luxury', color: '#7C3AED' },
  { value: 'beach', label: 'Beach', color: '#0369A1' },
  { value: 'city', label: 'City', color: '#047857' },
  { value: 'mountain', label: 'Mountain', color: '#B45309' },
  { value: 'budget', label: 'Budget', color: '#4B5563' },
];

type SortOption = 'recommended' | 'price-asc' | 'price-desc' | 'rating-desc';

const sortLabels: Record<SortOption, string> = {
  recommended: 'Recommended',
  'price-asc': 'Price: Low to High',
  'price-desc': 'Price: High to Low',
  'rating-desc': 'Top Rated',
};

export function SearchPage() {
  const { hotels } = useApp();
  const [searchParams, setSearchParams] = useSearchParams();

  const destination = searchParams.get('destination') || '';
  const checkIn = searchParams.get('checkIn') || '';
  const checkOut = searchParams.get('checkOut') || '';
  const guests = searchParams.get('guests') || '2';
  const rooms = searchParams.get('rooms') || '1';
  const typeParam = searchParams.get('type') || '';

  const [priceRange, setPriceRange] = useState<[number, number]>([0, 600]);
  const [minRating, setMinRating] = useState(0);
  const [selectedAmenities, setSelectedAmenities] = useState<string[]>([]);
  const [selectedTypes, setSelectedTypes] = useState<string[]>(typeParam ? [typeParam] : []);
  const [sortBy, setSortBy] = useState<SortOption>('recommended');
  const [showFilters, setShowFilters] = useState(false);
  const [showSortDrop, setShowSortDrop] = useState(false);

  const today = new Date().toISOString().split('T')[0];

  const toggleAmenity = (a: string) =>
    setSelectedAmenities(p => p.includes(a) ? p.filter(x => x !== a) : [...p, a]);

  const toggleType = (t: string) =>
    setSelectedTypes(p => p.includes(t) ? p.filter(x => x !== t) : [...p, t]);

  const clearFilters = () => {
    setPriceRange([0, 600]);
    setMinRating(0);
    setSelectedAmenities([]);
    setSelectedTypes([]);
  };

  const handleSearch = (params: {
    destination: string;
    checkIn: string;
    checkOut: string;
    guests: number;
    rooms: number;
  }) => {
    const p = new URLSearchParams();
    if (params.destination) p.set('destination', params.destination);
    if (params.checkIn) p.set('checkIn', params.checkIn);
    if (params.checkOut) p.set('checkOut', params.checkOut);
    p.set('guests', String(params.guests));
    p.set('rooms', String(params.rooms));
    setSearchParams(p);
  };

  const filtered = useMemo(() => {
    let results = hotels.filter(h => {
      if (destination && !h.name.toLowerCase().includes(destination.toLowerCase()) &&
        !h.location.toLowerCase().includes(destination.toLowerCase()) &&
        !h.city.toLowerCase().includes(destination.toLowerCase()) &&
        !h.country.toLowerCase().includes(destination.toLowerCase())) return false;
      if (h.price < priceRange[0] || h.price > priceRange[1]) return false;
      if (h.rating < minRating) return false;
      if (selectedAmenities.length > 0 && !selectedAmenities.every(a => h.amenities.includes(a))) return false;
      if (selectedTypes.length > 0 && !selectedTypes.includes(h.type) && !selectedTypes.includes(h.propertyType)) return false;
      return true;
    });

    return [...results].sort((a, b) => {
      if (sortBy === 'price-asc') return a.price - b.price;
      if (sortBy === 'price-desc') return b.price - a.price;
      if (sortBy === 'rating-desc') return b.rating - a.rating;
      return (b.featured ? 1 : 0) - (a.featured ? 1 : 0);
    });
  }, [hotels, destination, priceRange, minRating, selectedAmenities, selectedTypes, sortBy]);

  const activeFiltersCount = [
    priceRange[0] > 0 || priceRange[1] < 600,
    minRating > 0,
    selectedAmenities.length > 0,
    selectedTypes.length > 0,
  ].filter(Boolean).length;

  const nights = checkIn && checkOut
    ? Math.max(1, Math.ceil((new Date(checkOut).getTime() - new Date(checkIn).getTime()) / 86400000))
    : 1;

  const currentSearchParams = searchParams.toString();

  // Filter sidebar content (shared between desktop and mobile)
  const FilterContent = () => (
    <div className="space-y-6">
      {/* Price Range */}
      <div>
        <div className="flex items-center justify-between mb-3">
          <h4 className="font-semibold" style={{ color: '#1F2933', fontSize: '0.875rem' }}>Price per night</h4>
          <span className="text-xs font-medium px-2 py-0.5 rounded-md" style={{ backgroundColor: '#F0FAF7', color: '#0F4C5C' }}>
            Up to ${priceRange[1]}
          </span>
        </div>
        <input
          type="range" min={0} max={600} step={10}
          value={priceRange[1]}
          onChange={e => setPriceRange([priceRange[0], +e.target.value])}
          className="w-full accent-[#0F4C5C] h-1.5"
        />
        <div className="flex justify-between text-xs mt-2" style={{ color: '#9CA3AF' }}>
          <span>$0</span>
          <span>$600+</span>
        </div>
      </div>

      {/* Rating */}
      <div>
        <h4 className="font-semibold mb-3" style={{ color: '#1F2933', fontSize: '0.875rem' }}>Minimum rating</h4>
        <div className="grid grid-cols-4 gap-1.5">
          {[{ val: 0, label: 'Any' }, { val: 3, label: '3+' }, { val: 4, label: '4+' }, { val: 4.5, label: '4.5+' }].map(r => (
            <button
              key={r.val}
              onClick={() => setMinRating(r.val)}
              className="py-2 rounded-lg text-xs font-medium border transition-all"
              style={minRating === r.val
                ? { backgroundColor: '#0F4C5C', color: 'white', borderColor: '#0F4C5C' }
                : { backgroundColor: 'white', color: '#4B5563', borderColor: '#E5E7EB' }
              }
            >
              {r.val > 0 && <span className="text-amber-400">★</span>} {r.label}
            </button>
          ))}
        </div>
      </div>

      {/* Hotel Type */}
      <div>
        <h4 className="font-semibold mb-3" style={{ color: '#1F2933', fontSize: '0.875rem' }}>Hotel type</h4>
        <div className="flex flex-wrap gap-2">
          {hotelTypes.map(type => (
            <button
              key={type.value}
              onClick={() => toggleType(type.value)}
              className="px-3 py-1.5 rounded-lg text-xs font-medium border transition-all"
              style={selectedTypes.includes(type.value)
                ? { backgroundColor: type.color, color: 'white', borderColor: type.color }
                : { backgroundColor: 'white', color: '#4B5563', borderColor: '#E5E7EB' }
              }
            >
              {type.label}
            </button>
          ))}
        </div>
      </div>

      {/* Property Type */}
      <div>
        <h4 className="font-semibold mb-3" style={{ color: '#1F2933', fontSize: '0.875rem' }}>Property type</h4>
        <div className="space-y-2">
          {propertyTypes.map(type => (
            <label key={type.value} className="flex items-center gap-2.5 cursor-pointer group">
              <div
                className="w-4 h-4 rounded border-2 flex items-center justify-center flex-shrink-0 transition-colors"
                style={selectedTypes.includes(type.value)
                  ? { backgroundColor: '#0F4C5C', borderColor: '#0F4C5C' }
                  : { borderColor: '#D1D5DB' }
                }
                onClick={() => toggleType(type.value)}
              >
                {selectedTypes.includes(type.value) && (
                  <svg width="8" height="8" viewBox="0 0 8 8" fill="none">
                    <path d="M1 4L3 6L7 2" stroke="white" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round"/>
                  </svg>
                )}
              </div>
              <span className="text-sm" style={{ color: '#374151' }}>{type.label}</span>
            </label>
          ))}
        </div>
      </div>

      {/* Amenities */}
      <div>
        <h4 className="font-semibold mb-3" style={{ color: '#1F2933', fontSize: '0.875rem' }}>Amenities</h4>
        <div className="space-y-2">
          {allAmenities.map(a => (
            <label key={a} className="flex items-center gap-2.5 cursor-pointer">
              <div
                className="w-4 h-4 rounded border-2 flex items-center justify-center flex-shrink-0 transition-colors"
                style={selectedAmenities.includes(a)
                  ? { backgroundColor: '#0F4C5C', borderColor: '#0F4C5C' }
                  : { borderColor: '#D1D5DB' }
                }
                onClick={() => toggleAmenity(a)}
              >
                {selectedAmenities.includes(a) && (
                  <svg width="8" height="8" viewBox="0 0 8 8" fill="none">
                    <path d="M1 4L3 6L7 2" stroke="white" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round"/>
                  </svg>
                )}
              </div>
              <span className="text-sm" style={{ color: '#374151' }}>{a}</span>
            </label>
          ))}
        </div>
      </div>
    </div>
  );

  return (
    <div style={{ backgroundColor: '#F8FAFC', minHeight: '100vh' }}>
      {/* ── Sticky Search Bar ── */}
      <div className="sticky top-16 z-40 bg-white border-b border-gray-200 shadow-sm">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 py-3">
          <SearchBar
            compact
            initialDestination={destination}
            initialCheckIn={checkIn}
            initialCheckOut={checkOut}
            initialGuests={parseInt(guests) || 2}
            initialRooms={parseInt(rooms) || 1}
            onSearch={handleSearch}
          />
        </div>
      </div>

      <div className="max-w-7xl mx-auto px-4 sm:px-6 py-8">
        <div className="flex gap-8">
          {/* ── Desktop Filter Sidebar ── */}
          <aside className="hidden lg:block w-64 flex-shrink-0">
            <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-5 sticky top-36">
              <div className="flex items-center justify-between mb-5">
                <div className="flex items-center gap-2">
                  <SlidersHorizontal size={15} style={{ color: '#0F4C5C' }} />
                  <span className="font-bold text-sm" style={{ color: '#1F2933' }}>Filters</span>
                  {activeFiltersCount > 0 && (
                    <span className="w-5 h-5 rounded-full text-white text-xs flex items-center justify-center font-bold" style={{ backgroundColor: '#FF8C42' }}>
                      {activeFiltersCount}
                    </span>
                  )}
                </div>
                {activeFiltersCount > 0 && (
                  <button onClick={clearFilters} className="text-xs font-medium hover:underline" style={{ color: '#FF8C42' }}>
                    Clear all
                  </button>
                )}
              </div>
              <FilterContent />
            </div>
          </aside>

          {/* ── Main Results ── */}
          <div className="flex-1 min-w-0">
            {/* Results Header */}
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 mb-6">
              <div>
                <h1 className="font-bold" style={{ color: '#1F2933', fontSize: '1.25rem' }}>
                  {destination ? `Results for "${destination}"` : 'All Hotels'}
                </h1>
                <p className="mt-0.5" style={{ color: '#6B7280', fontSize: '0.875rem' }}>
                  <span className="font-semibold" style={{ color: '#0F4C5C' }}>{filtered.length}</span> properties found
                  {checkIn && checkOut && ` · ${nights} night${nights > 1 ? 's' : ''}`}
                  {guests && ` · ${guests} guest${+guests > 1 ? 's' : ''}`}
                </p>
              </div>

              <div className="flex items-center gap-2">
                {/* Mobile filter toggle */}
                <button
                  onClick={() => setShowFilters(!showFilters)}
                  className="lg:hidden flex items-center gap-2 px-3.5 py-2 rounded-lg border text-sm font-medium hover:border-gray-300 transition-colors"
                  style={showFilters
                    ? { backgroundColor: '#0F4C5C', color: 'white', borderColor: '#0F4C5C' }
                    : { backgroundColor: 'white', color: '#374151', borderColor: '#E5E7EB' }
                  }
                >
                  <Filter size={14} />
                  Filters
                  {activeFiltersCount > 0 && (
                    <span className="w-4 h-4 rounded-full text-white text-xs flex items-center justify-center font-bold" style={{ backgroundColor: '#FF8C42', fontSize: '10px' }}>
                      {activeFiltersCount}
                    </span>
                  )}
                </button>

                {/* Sort dropdown */}
                <div className="relative">
                  <button
                    onClick={() => setShowSortDrop(!showSortDrop)}
                    className="flex items-center gap-2 px-3.5 py-2 rounded-lg border border-gray-200 text-sm font-medium hover:border-gray-300 transition-colors bg-white"
                    style={{ color: '#374151' }}
                  >
                    <ArrowUpDown size={14} style={{ color: '#0F4C5C' }} />
                    {sortLabels[sortBy]}
                    <ChevronDown size={13} style={{ color: '#9CA3AF' }} />
                  </button>
                  {showSortDrop && (
                    <>
                      <div className="fixed inset-0 z-10" onClick={() => setShowSortDrop(false)} />
                      <div className="absolute right-0 top-full mt-2 bg-white border border-gray-100 rounded-xl shadow-xl py-1 w-52 z-20">
                        {(Object.keys(sortLabels) as SortOption[]).map(opt => (
                          <button
                            key={opt}
                            onClick={() => { setSortBy(opt); setShowSortDrop(false); }}
                            className="w-full text-left px-4 py-2.5 text-sm hover:bg-gray-50 transition-colors flex items-center justify-between"
                            style={{ color: sortBy === opt ? '#0F4C5C' : '#374151', fontWeight: sortBy === opt ? 600 : 400 }}
                          >
                            {sortLabels[opt]}
                            {sortBy === opt && (
                              <span className="w-1.5 h-1.5 rounded-full" style={{ backgroundColor: '#0F4C5C' }} />
                            )}
                          </button>
                        ))}
                      </div>
                    </>
                  )}
                </div>
              </div>
            </div>

            {/* Active filter chips */}
            {activeFiltersCount > 0 && (
              <div className="flex flex-wrap gap-2 mb-4">
                {priceRange[1] < 600 && (
                  <span className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-medium" style={{ backgroundColor: '#E8F4F7', color: '#0F4C5C' }}>
                    <TrendingDown size={11} /> Up to ${priceRange[1]}/night
                    <button onClick={() => setPriceRange([0, 600])} className="ml-0.5 hover:text-red-500"><X size={10} /></button>
                  </span>
                )}
                {minRating > 0 && (
                  <span className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-medium" style={{ backgroundColor: '#FFFBEB', color: '#B45309' }}>
                    <Star size={10} className="fill-current" /> {minRating}+ rating
                    <button onClick={() => setMinRating(0)} className="ml-0.5 hover:text-red-500"><X size={10} /></button>
                  </span>
                )}
                {selectedTypes.map(t => (
                  <span key={t} className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-medium capitalize" style={{ backgroundColor: '#F3F4F6', color: '#374151' }}>
                    {t}
                    <button onClick={() => toggleType(t)} className="ml-0.5 hover:text-red-500"><X size={10} /></button>
                  </span>
                ))}
                {selectedAmenities.map(a => (
                  <span key={a} className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-medium" style={{ backgroundColor: '#F3F4F6', color: '#374151' }}>
                    {a}
                    <button onClick={() => toggleAmenity(a)} className="ml-0.5 hover:text-red-500"><X size={10} /></button>
                  </span>
                ))}
              </div>
            )}

            {/* Mobile Filters Panel */}
            {showFilters && (
              <div className="lg:hidden bg-white rounded-2xl border border-gray-100 shadow-sm p-5 mb-6">
                <div className="flex items-center justify-between mb-5">
                  <span className="font-bold text-sm" style={{ color: '#1F2933' }}>Filters</span>
                  <div className="flex items-center gap-3">
                    {activeFiltersCount > 0 && (
                      <button onClick={clearFilters} className="text-xs font-medium" style={{ color: '#FF8C42' }}>Clear all</button>
                    )}
                    <button onClick={() => setShowFilters(false)} className="p-1.5 rounded-lg hover:bg-gray-100 transition-colors">
                      <X size={16} style={{ color: '#6B7280' }} />
                    </button>
                  </div>
                </div>
                <FilterContent />
                <div className="mt-6 pt-4 border-t border-gray-100">
                  <button
                    onClick={() => setShowFilters(false)}
                    className="w-full py-3 rounded-xl text-white font-semibold hover:opacity-90 transition-all"
                    style={{ backgroundColor: '#0F4C5C' }}
                  >
                    Show {filtered.length} Results
                  </button>
                </div>
              </div>
            )}

            {/* Hotel Grid */}
            {filtered.length > 0 ? (
              <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-3 gap-5">
                {filtered.map(hotel => (
                  <HotelCard
                    key={hotel.id}
                    hotel={hotel}
                    searchParams={currentSearchParams}
                  />
                ))}
              </div>
            ) : (
              <div className="text-center py-24 bg-white rounded-2xl border border-gray-100">
                <div className="w-16 h-16 rounded-2xl flex items-center justify-center mx-auto mb-4" style={{ backgroundColor: '#E8F4F7' }}>
                  <Search size={26} style={{ color: '#0F4C5C' }} />
                </div>
                <h3 className="font-bold mb-2" style={{ color: '#1F2933', fontSize: '1.1rem' }}>No hotels found</h3>
                <p className="mb-6" style={{ color: '#6B7280', fontSize: '0.875rem' }}>
                  Try adjusting your filters or search for a different destination
                </p>
                <button
                  onClick={clearFilters}
                  className="px-5 py-2.5 rounded-xl text-white text-sm font-semibold hover:opacity-90 transition-all"
                  style={{ backgroundColor: '#FF8C42' }}
                >
                  Clear All Filters
                </button>
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}