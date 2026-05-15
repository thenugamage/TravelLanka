import { Outlet } from 'react-router';
import { Footer } from './Footer';

export function Layout() {
  return (
    <div className="min-h-screen bg-[#0E1320] text-white">
      <Outlet />
      <Footer />
    </div>
  );
}
