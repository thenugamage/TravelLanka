import { Link } from 'react-router';
import { MapPin, ArrowLeft, Search, Home } from 'lucide-react';

export function NotFoundPage() {
  return (
    <div className="flex flex-col items-center justify-center min-h-[70vh] px-4 text-center" style={{ backgroundColor: '#F8FAFC' }}>
      <div className="max-w-md">
        {/* Illustration */}
        <div className="relative w-24 h-24 mx-auto mb-8">
          <div className="w-24 h-24 rounded-3xl flex items-center justify-center" style={{ backgroundColor: '#E8F4F7' }}>
            <MapPin size={40} style={{ color: '#0F4C5C' }} />
          </div>
          <div className="absolute -top-1 -right-1 w-8 h-8 rounded-full flex items-center justify-center" style={{ backgroundColor: '#FF8C42' }}>
            <span className="text-white font-black" style={{ fontSize: '0.875rem' }}>?</span>
          </div>
        </div>

        <div className="mb-2 font-black" style={{ color: '#E5E7EB', fontSize: '5rem', lineHeight: 1 }}>404</div>

        <h1 className="mb-3" style={{ color: '#1F2933', fontSize: '1.5rem', fontWeight: 800 }}>
          Page not found
        </h1>
        <p className="mb-8 leading-relaxed" style={{ color: '#6B7280', fontSize: '1rem' }}>
          We couldn't find the page you're looking for. The destination might not exist or the URL may have changed.
        </p>

        <div className="flex flex-col sm:flex-row gap-3 justify-center">
          <Link
            to="/"
            className="flex items-center justify-center gap-2 px-6 py-3 rounded-xl text-white font-semibold hover:opacity-90 transition-all active:scale-95"
            style={{ backgroundColor: '#0F4C5C' }}
          >
            <Home size={16} />
            Go Home
          </Link>
          <Link
            to="/search"
            className="flex items-center justify-center gap-2 px-6 py-3 rounded-xl font-semibold border border-gray-200 hover:bg-white hover:shadow-sm transition-all"
            style={{ color: '#374151' }}
          >
            <Search size={16} />
            Browse Hotels
          </Link>
        </div>
      </div>
    </div>
  );
}
