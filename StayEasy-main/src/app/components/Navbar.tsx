import { useState } from 'react';
import { Link, useNavigate, useLocation } from 'react-router';
import { useApp } from '../context/AppContext';
import {
  Building2, Search, Menu, X, ShieldCheck,
  LogOut, LogIn, Heart, LayoutDashboard,
} from 'lucide-react';

export function Navbar() {
  const { isLoggedIn, login, logout, currentUser, savedHotels } = useApp();
  const [menuOpen, setMenuOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const navigate = useNavigate();
  const location = useLocation();

  const handleSearch = (e: React.FormEvent) => {
    e.preventDefault();
    if (searchQuery.trim()) {
      navigate(`/search?destination=${encodeURIComponent(searchQuery)}`);
      setMenuOpen(false);
      setSearchQuery('');
    }
  };

  const isActive = (path: string) =>
    path === '/' ? location.pathname === '/' : location.pathname.startsWith(path);

  const navLinks = [
    { to: '/search', label: 'Explore' },
    { to: '/dashboard', label: 'My Trips', icon: <LayoutDashboard size={13} /> },
    { to: '/admin', label: 'Admin', icon: <ShieldCheck size={13} /> },
  ];

  return (
    <nav className="sticky top-0 z-50" style={{ backgroundColor: '#0F4C5C', boxShadow: '0 1px 0 rgba(255,255,255,0.08), 0 4px 16px rgba(0,0,0,0.15)' }}>
      <div className="max-w-7xl mx-auto px-4 sm:px-6">
        <div className="flex items-center justify-between h-16 gap-4">
          {/* Logo */}
          <Link to="/" className="flex items-center gap-2.5 flex-shrink-0 group">
            <div className="w-8 h-8 rounded-lg flex items-center justify-center transition-transform group-hover:scale-105" style={{ backgroundColor: '#FF8C42' }}>
              <Building2 size={17} className="text-white" />
            </div>
            <span className="text-white font-bold tracking-tight" style={{ fontSize: '1.125rem' }}>StayEasy</span>
            <span className="hidden sm:inline-flex items-center text-xs px-2 py-0.5 rounded-full border" style={{ backgroundColor: 'rgba(255,255,255,0.08)', borderColor: 'rgba(255,255,255,0.15)', color: 'rgba(255,255,255,0.55)' }}>
              Demo
            </span>
          </Link>

          {/* Desktop Search */}
          <form onSubmit={handleSearch} className="hidden md:flex flex-1 max-w-xs">
            <div className="flex items-center w-full rounded-lg overflow-hidden transition-all" style={{ backgroundColor: 'rgba(255,255,255,0.1)', border: '1px solid rgba(255,255,255,0.15)' }}
              onMouseEnter={e => (e.currentTarget.style.backgroundColor = 'rgba(255,255,255,0.15)')}
              onMouseLeave={e => (e.currentTarget.style.backgroundColor = 'rgba(255,255,255,0.1)')}
            >
              <Search size={14} className="ml-3 flex-shrink-0" style={{ color: 'rgba(255,255,255,0.5)' }} />
              <input
                type="text"
                placeholder="Search destinations..."
                value={searchQuery}
                onChange={e => setSearchQuery(e.target.value)}
                className="flex-1 bg-transparent text-white px-3 py-2 outline-none"
                style={{ fontSize: '0.875rem', color: 'white' }}
              />
              {searchQuery && (
                <button type="button" onClick={() => setSearchQuery('')} className="pr-2" style={{ color: 'rgba(255,255,255,0.5)' }}>
                  <X size={14} />
                </button>
              )}
            </div>
          </form>

          {/* Desktop Nav */}
          <div className="hidden md:flex items-center gap-0.5">
            {navLinks.map(link => (
              <Link
                key={link.to}
                to={link.to}
                className={`flex items-center gap-1.5 px-3.5 py-2 rounded-lg text-sm font-medium transition-all duration-150 ${
                  isActive(link.to)
                    ? 'text-white'
                    : 'hover:text-white'
                }`}
                style={isActive(link.to)
                  ? { backgroundColor: 'rgba(255,255,255,0.18)', color: 'white' }
                  : { color: 'rgba(255,255,255,0.7)' }
                }
              >
                {link.icon}
                {link.label}
              </Link>
            ))}

            <div className="w-px h-5 mx-2" style={{ backgroundColor: 'rgba(255,255,255,0.15)' }} />

            {isLoggedIn ? (
              <div className="flex items-center gap-1.5">
                <Link
                  to="/dashboard"
                  className="relative p-2 rounded-lg transition-colors"
                  style={{ color: 'rgba(255,255,255,0.7)' }}
                  title="Saved hotels"
                  onMouseEnter={e => { (e.currentTarget as HTMLElement).style.backgroundColor = 'rgba(255,255,255,0.1)'; (e.currentTarget as HTMLElement).style.color = 'white'; }}
                  onMouseLeave={e => { (e.currentTarget as HTMLElement).style.backgroundColor = 'transparent'; (e.currentTarget as HTMLElement).style.color = 'rgba(255,255,255,0.7)'; }}
                >
                  <Heart size={17} />
                  {savedHotels.length > 0 && (
                    <span className="absolute -top-0.5 -right-0.5 w-4 h-4 rounded-full text-white font-semibold flex items-center justify-center" style={{ backgroundColor: '#FF8C42', fontSize: '10px' }}>
                      {savedHotels.length}
                    </span>
                  )}
                </Link>

                <div className="flex items-center gap-2 px-3 py-1.5 rounded-lg" style={{ backgroundColor: 'rgba(255,255,255,0.1)', border: '1px solid rgba(255,255,255,0.12)' }}>
                  <div
                    className="w-6 h-6 rounded-full flex items-center justify-center text-white font-bold flex-shrink-0"
                    style={{ backgroundColor: '#FF8C42', fontSize: '10px' }}
                  >
                    {currentUser.name.split(' ').map(n => n[0]).join('')}
                  </div>
                  <span className="text-white text-sm font-medium">{currentUser.name.split(' ')[0]}</span>
                </div>

                <button
                  onClick={logout}
                  className="p-2 rounded-lg transition-colors"
                  style={{ color: 'rgba(255,255,255,0.5)' }}
                  title="Logout"
                  onMouseEnter={e => { (e.currentTarget as HTMLElement).style.backgroundColor = 'rgba(255,255,255,0.1)'; (e.currentTarget as HTMLElement).style.color = 'white'; }}
                  onMouseLeave={e => { (e.currentTarget as HTMLElement).style.backgroundColor = 'transparent'; (e.currentTarget as HTMLElement).style.color = 'rgba(255,255,255,0.5)'; }}
                >
                  <LogOut size={16} />
                </button>
              </div>
            ) : (
              <button
                onClick={login}
                className="flex items-center gap-2 px-4 py-2 rounded-lg text-sm font-semibold text-white transition-all hover:opacity-90 active:scale-95"
                style={{ backgroundColor: '#FF8C42' }}
              >
                <LogIn size={15} />
                Sign In
              </button>
            )}
          </div>

          {/* Mobile Menu Button */}
          <button
            onClick={() => setMenuOpen(!menuOpen)}
            className="md:hidden p-2 rounded-lg transition-colors text-white"
            style={{ backgroundColor: menuOpen ? 'rgba(255,255,255,0.15)' : 'transparent' }}
          >
            {menuOpen ? <X size={21} /> : <Menu size={21} />}
          </button>
        </div>
      </div>

      {/* Mobile Menu */}
      {menuOpen && (
        <div className="md:hidden px-4 pb-4 pt-2 space-y-1" style={{ borderTop: '1px solid rgba(255,255,255,0.1)' }}>
          <form onSubmit={handleSearch} className="flex items-center rounded-lg overflow-hidden mb-3" style={{ backgroundColor: 'rgba(255,255,255,0.1)', border: '1px solid rgba(255,255,255,0.15)' }}>
            <Search size={14} className="ml-3 flex-shrink-0" style={{ color: 'rgba(255,255,255,0.5)' }} />
            <input
              type="text"
              placeholder="Search destinations..."
              value={searchQuery}
              onChange={e => setSearchQuery(e.target.value)}
              className="flex-1 bg-transparent text-white placeholder-white/40 px-3 py-2.5 text-sm outline-none"
            />
          </form>

          {navLinks.map(link => (
            <Link
              key={link.to}
              to={link.to}
              onClick={() => setMenuOpen(false)}
              className={`flex items-center gap-2 px-4 py-2.5 rounded-lg text-sm font-medium transition-colors ${
                isActive(link.to)
                  ? 'text-white'
                  : 'hover:text-white'
              }`}
              style={isActive(link.to)
                ? { backgroundColor: 'rgba(255,255,255,0.18)', color: 'white' }
                : { color: 'rgba(255,255,255,0.7)' }
              }
            >
              {link.icon}
              {link.label}
            </Link>
          ))}

          <div className="pt-2 mt-2" style={{ borderTop: '1px solid rgba(255,255,255,0.1)' }}>
            <button
              onClick={() => { isLoggedIn ? logout() : login(); setMenuOpen(false); }}
              className="w-full px-4 py-2.5 rounded-lg text-sm font-semibold text-white flex items-center justify-center gap-2 transition-all hover:opacity-90"
              style={{ backgroundColor: '#FF8C42' }}
            >
              {isLoggedIn ? <><LogOut size={15} /> Sign Out</> : <><LogIn size={15} /> Sign In</>}
            </button>
          </div>
        </div>
      )}
    </nav>
  );
}
