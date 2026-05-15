import { createBrowserRouter } from 'react-router';
import { Root } from './pages/Root';
import { HomePage } from './pages/HomePage';
import { SearchPage } from './pages/SearchPage';
import { HotelDetailsPage } from './pages/HotelDetailsPage';
import { BookingPage } from './pages/BookingPage';
import { DashboardPage } from './pages/DashboardPage';
import { AdminPage } from './pages/AdminPage';
import { NotFoundPage } from './pages/NotFoundPage';
import { PrivacyPolicyPage } from './pages/PrivacyPolicyPage';
import { TermsOfServicePage } from './pages/TermsOfServicePage';

export const router = createBrowserRouter([
  {
    path: '/',
    Component: Root,
    children: [
      { index: true, Component: HomePage },
      { path: 'search', Component: SearchPage },
      { path: 'hotel/:id', Component: HotelDetailsPage },
      { path: 'booking/:id', Component: BookingPage },
      { path: 'dashboard', Component: DashboardPage },
      { path: 'admin', Component: AdminPage },
      { path: 'privacy', Component: PrivacyPolicyPage },
      { path: 'terms', Component: TermsOfServicePage },
      { path: '*', Component: NotFoundPage },
    ],
  },
]);
