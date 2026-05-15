import { Outlet, ScrollRestoration, Link } from 'react-router';
import { AppProvider } from '../context/AppContext';
import { Navbar } from '../components/Navbar';
import { Building2, MapPin, Globe } from 'lucide-react';

const footerLinks = {
  Destinations: ['Maldives', 'Bali', 'Paris', 'New York', 'Tokyo', 'Barcelona'],
  Categories: ['Luxury Hotels', 'Budget Stays', 'Beach Resorts', 'City Hotels', 'Mountain Lodges'],
  Platform: ['API Documentation', 'Admin Panel', 'My Dashboard', 'Help & Support'],
};

export function Root() {
  return (
    <AppProvider>
      <div className="min-h-screen flex flex-col" style={{ backgroundColor: '#F8FAFC', fontFamily: "'DM Sans', sans-serif" }}>
        <Navbar />
        <main className="flex-1">
          <Outlet />
        </main>

        {/* ── Footer ── */}
        <footer style={{ backgroundColor: '#0A3543', borderTop: '1px solid rgba(255,255,255,0.06)' }}>
          <div className="max-w-7xl mx-auto px-4 sm:px-6 pt-12 pb-8">
            {/* Top row */}
            <div className="grid grid-cols-2 md:grid-cols-4 gap-8 mb-10">
              {/* Brand */}
              <div className="col-span-2 md:col-span-1">
                <div className="flex items-center gap-2.5 mb-4">
                  <div className="w-8 h-8 rounded-lg flex items-center justify-center flex-shrink-0" style={{ backgroundColor: '#FF8C42' }}>
                    <Building2 size={17} className="text-white" />
                  </div>
                  <span className="text-white font-bold" style={{ fontSize: '1.125rem' }}>StayEasy</span>
                </div>
                <p className="leading-relaxed mb-4" style={{ color: 'rgba(255,255,255,0.45)', fontSize: '0.875rem' }}>
                  A demo hotel booking platform built for academic and prototype purposes.
                </p>
                <div className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg" style={{ backgroundColor: 'rgba(255,255,255,0.06)', border: '1px solid rgba(255,255,255,0.1)' }}>
                  <span className="w-1.5 h-1.5 rounded-full bg-green-400 flex-shrink-0" />
                  <span style={{ color: 'rgba(255,255,255,0.4)', fontSize: '0.75rem' }}>API Status: Online · v1.0.0</span>
                </div>
              </div>

              {/* Links */}
              {Object.entries(footerLinks).map(([section, links]) => (
                <div key={section}>
                  <h4 className="font-bold mb-4" style={{ color: 'rgba(255,255,255,0.7)', fontSize: '0.8125rem', letterSpacing: '0.05em' }}>
                    {section.toUpperCase()}
                  </h4>
                  <ul className="space-y-2.5">
                    {links.map(link => (
                      <li key={link}>
                        <span
                          className="cursor-pointer transition-colors"
                          style={{ color: 'rgba(255,255,255,0.35)', fontSize: '0.875rem' }}
                          onMouseEnter={e => (e.currentTarget.style.color = 'rgba(255,255,255,0.65)')}
                          onMouseLeave={e => (e.currentTarget.style.color = 'rgba(255,255,255,0.35)')}
                        >
                          {link}
                        </span>
                      </li>
                    ))}
                  </ul>
                </div>
              ))}
            </div>

            {/* Divider */}
            <div style={{ borderTop: '1px solid rgba(255,255,255,0.08)' }} className="pt-6">
              <div className="flex flex-col sm:flex-row items-center justify-between gap-4">
                <p style={{ color: 'rgba(255,255,255,0.25)', fontSize: '0.8125rem' }}>
                  © 2025 StayEasy Demo Platform · Not for commercial use
                </p>
                <div className="flex items-center gap-4" style={{ color: 'rgba(255,255,255,0.25)', fontSize: '0.8125rem' }}>
                  <Link
                    to="/privacy"
                    className="transition-colors hover:underline"
                    style={{ color: 'rgba(255,255,255,0.35)' }}
                    onMouseEnter={e => (e.currentTarget.style.color = 'rgba(255,255,255,0.6)')}
                    onMouseLeave={e => (e.currentTarget.style.color = 'rgba(255,255,255,0.35)')}
                  >
                    Privacy Policy
                  </Link>
                  <Link
                    to="/terms"
                    className="transition-colors hover:underline"
                    style={{ color: 'rgba(255,255,255,0.35)' }}
                    onMouseEnter={e => (e.currentTarget.style.color = 'rgba(255,255,255,0.6)')}
                    onMouseLeave={e => (e.currentTarget.style.color = 'rgba(255,255,255,0.35)')}
                  >
                    Terms of Service
                  </Link>
                  <span className="flex items-center gap-1.5">
                    <Globe size={12} />
                    Sample Pricing Only
                  </span>
                  <span className="flex items-center gap-1.5">
                    <MapPin size={12} />
                    10 Properties · Demo Data
                  </span>
                </div>
              </div>
            </div>
          </div>
        </footer>

        <ScrollRestoration />
      </div>
    </AppProvider>
  );
}
