import { Link } from 'react-router';
import { Star, MapPin, Wifi, Waves, Wind, Heart, Utensils, Dumbbell, Sparkles } from 'lucide-react';
import { Hotel } from '../data/hotels';
import { useApp } from '../context/AppContext';

interface HotelCardProps {
  hotel: Hotel;
  compact?: boolean;
  searchParams?: string;
}

const amenityIcons: Record<string, React.ReactNode> = {
  WiFi: <Wifi size={11} />,
  Pool: <Waves size={11} />,
  AC: <Wind size={11} />,
  Restaurant: <Utensils size={11} />,
  Gym: <Dumbbell size={11} />,
};

const typeConfig: Record<string, { color: string; bg: string }> = {
  luxury:   { color: '#7C3AED', bg: 'rgba(124,58,237,0.85)' },
  beach:    { color: '#0369A1', bg: 'rgba(3,105,161,0.85)' },
  city:     { color: '#047857', bg: 'rgba(4,120,87,0.85)' },
  mountain: { color: '#B45309', bg: 'rgba(180,83,9,0.85)' },
  budget:   { color: '#4B5563', bg: 'rgba(75,85,99,0.85)' },
};

export function HotelCard({ hotel, compact = false, searchParams = '' }: HotelCardProps) {
  const { savedHotels, toggleSavedHotel } = useApp();
  const isSaved = savedHotels.includes(hotel.id);
  const topAmenities = hotel.amenities.slice(0, 3);
  const cfg = typeConfig[hotel.type] || { color: '#0F4C5C', bg: 'rgba(15,76,92,0.85)' };

  const ratingLabel = hotel.rating >= 4.8 ? 'Exceptional' : hotel.rating >= 4.5 ? 'Excellent' : hotel.rating >= 4.0 ? 'Very Good' : 'Good';

  return (
    <div className="bg-white rounded-2xl overflow-hidden border border-gray-100 shadow-sm hover:shadow-xl hover:-translate-y-0.5 transition-all duration-300 group flex flex-col">
      {/* Image */}
      <div className="relative overflow-hidden flex-shrink-0" style={{ height: compact ? '180px' : '216px' }}>
        <img
          src={hotel.image}
          alt={hotel.name}
          className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-700"
        />
        {/* Gradient overlay */}
        <div className="absolute inset-0 bg-gradient-to-t from-black/40 via-transparent to-transparent" />

        {/* Save button */}
        <button
          onClick={e => { e.preventDefault(); e.stopPropagation(); toggleSavedHotel(hotel.id); }}
          className={`absolute top-3 right-3 w-9 h-9 rounded-full flex items-center justify-center transition-all duration-200 shadow-md ${
            isSaved ? 'bg-white' : 'bg-white/90 hover:bg-white'
          }`}
        >
          <Heart
            size={16}
            className={`transition-colors ${isSaved ? 'fill-red-500 text-red-500' : 'text-gray-500 group-hover:text-gray-700'}`}
          />
        </button>

        {/* Type badge */}
        <span
          className="absolute top-3 left-3 px-2.5 py-1 rounded-lg text-xs font-semibold text-white capitalize backdrop-blur-sm"
          style={{ backgroundColor: cfg.bg }}
        >
          {hotel.type}
        </span>

        {/* Featured badge */}
        {hotel.featured && (
          <span className="absolute bottom-3 left-3 flex items-center gap-1 px-2 py-0.5 rounded-md text-xs font-medium text-white bg-black/40 backdrop-blur-sm">
            <Sparkles size={10} className="text-amber-300" />
            Featured
          </span>
        )}
      </div>

      {/* Content */}
      <div className="p-5 flex flex-col flex-1">
        {/* Title row */}
        <div className="flex items-start justify-between gap-2 mb-1.5">
          <h3 className="font-semibold leading-snug line-clamp-1" style={{ color: '#1F2933', fontSize: '0.95rem' }}>
            {hotel.name}
          </h3>
          <div className="flex items-center gap-1 flex-shrink-0 mt-0.5 px-1.5 py-0.5 rounded-md" style={{ backgroundColor: '#F0FAF7' }}>
            <Star size={11} className="fill-amber-400 text-amber-400" />
            <span className="text-xs font-bold" style={{ color: '#1F2933' }}>{hotel.rating}</span>
          </div>
        </div>

        {/* Location + reviews */}
        <div className="flex items-center gap-1 mb-1" style={{ color: '#6B7280' }}>
          <MapPin size={12} className="flex-shrink-0" />
          <span className="text-xs truncate">{hotel.location}</span>
        </div>
        <p className="text-xs mb-3.5" style={{ color: '#9CA3AF' }}>
          {ratingLabel} · {hotel.reviewCount.toLocaleString()} reviews
        </p>

        {/* Amenities */}
        <div className="flex gap-1.5 flex-wrap mb-4">
          {topAmenities.map(amenity => (
            <span
              key={amenity}
              className="flex items-center gap-1 px-2 py-1 rounded-lg text-xs border"
              style={{ backgroundColor: '#F8FAFC', color: '#4B5563', borderColor: '#E5E7EB' }}
            >
              {amenityIcons[amenity]}
              {amenity}
            </span>
          ))}
          {hotel.amenities.length > 3 && (
            <span className="px-2 py-1 rounded-lg text-xs border" style={{ backgroundColor: '#F8FAFC', color: '#9CA3AF', borderColor: '#E5E7EB' }}>
              +{hotel.amenities.length - 3} more
            </span>
          )}
        </div>

        {/* Divider */}
        <div className="border-t border-gray-100 mb-4" />

        {/* Price + CTA */}
        <div className="flex items-center justify-between mt-auto">
          <div>
            <div className="flex items-baseline gap-1">
              <span className="font-bold" style={{ color: '#0F4C5C', fontSize: '1.25rem' }}>${hotel.price}</span>
              <span className="text-xs" style={{ color: '#9CA3AF' }}>/night</span>
            </div>
            <p className="text-xs" style={{ color: '#9CA3AF' }}>taxes & fees extra</p>
          </div>
          <Link
            to={`/hotel/${hotel.id}${searchParams ? '?' + searchParams : ''}`}
            className="px-4 py-2 rounded-xl text-sm font-semibold text-white transition-all duration-200 hover:opacity-90 hover:shadow-md active:scale-95"
            style={{ backgroundColor: '#FF8C42' }}
          >
            View Details
          </Link>
        </div>
      </div>
    </div>
  );
}
