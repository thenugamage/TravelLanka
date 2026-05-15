import React, { createContext, useContext, useState, useEffect } from 'react';
import { Hotel, Booking, initialHotels, mockBookings } from '../data/hotels';

interface AppContextType {
  hotels: Hotel[];
  bookings: Booking[];
  savedHotels: string[];
  isLoggedIn: boolean;
  currentUser: { name: string; email: string };
  addBooking: (booking: Booking) => void;
  toggleSavedHotel: (hotelId: string) => void;
  login: () => void;
  logout: () => void;
  addHotel: (hotel: Hotel) => void;
  updateHotel: (hotel: Hotel) => void;
  deleteHotel: (hotelId: string) => void;
  getHotelById: (id: string) => Hotel | undefined;
}

const AppContext = createContext<AppContextType | null>(null);

const getStored = <T,>(key: string, fallback: T): T => {
  try {
    const val = localStorage.getItem(key);
    return val ? JSON.parse(val) : fallback;
  } catch {
    return fallback;
  }
};

export function AppProvider({ children }: { children: React.ReactNode }) {
  const [hotels, setHotels] = useState<Hotel[]>(() => getStored('se_hotels', initialHotels));
  const [bookings, setBookings] = useState<Booking[]>(() => getStored('se_bookings', mockBookings));
  const [savedHotels, setSavedHotels] = useState<string[]>(() => getStored('se_saved', ['h6', 'h9']));
  const [isLoggedIn, setIsLoggedIn] = useState(true);

  const currentUser = { name: 'Alex Johnson', email: 'alex@example.com' };

  useEffect(() => { localStorage.setItem('se_hotels', JSON.stringify(hotels)); }, [hotels]);
  useEffect(() => { localStorage.setItem('se_bookings', JSON.stringify(bookings)); }, [bookings]);
  useEffect(() => { localStorage.setItem('se_saved', JSON.stringify(savedHotels)); }, [savedHotels]);

  const addBooking = (booking: Booking) => setBookings(prev => [booking, ...prev]);

  const toggleSavedHotel = (hotelId: string) => {
    setSavedHotels(prev =>
      prev.includes(hotelId) ? prev.filter(id => id !== hotelId) : [...prev, hotelId]
    );
  };

  const addHotel = (hotel: Hotel) => setHotels(prev => [...prev, hotel]);
  const updateHotel = (hotel: Hotel) => setHotels(prev => prev.map(h => h.id === hotel.id ? hotel : h));
  const deleteHotel = (hotelId: string) => setHotels(prev => prev.filter(h => h.id !== hotelId));
  const getHotelById = (id: string) => hotels.find(h => h.id === id);

  return (
    <AppContext.Provider value={{
      hotels, bookings, savedHotels, isLoggedIn, currentUser,
      addBooking, toggleSavedHotel,
      login: () => setIsLoggedIn(true),
      logout: () => setIsLoggedIn(false),
      addHotel, updateHotel, deleteHotel, getHotelById,
    }}>
      {children}
    </AppContext.Provider>
  );
}

export function useApp() {
  const ctx = useContext(AppContext);
  if (!ctx) throw new Error('useApp must be used within AppProvider');
  return ctx;
}
