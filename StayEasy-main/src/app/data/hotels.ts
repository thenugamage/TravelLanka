export interface Hotel {
  id: string;
  name: string;
  location: string;
  city: string;
  country: string;
  price: number;
  rating: number;
  reviewCount: number;
  image: string;
  images: string[];
  amenities: string[];
  description: string;
  type: 'luxury' | 'budget' | 'beach' | 'city' | 'mountain';
  propertyType: 'hotel' | 'resort' | 'villa' | 'hostel';
  featured: boolean;
}

export interface Booking {
  id: string;
  hotelId: string;
  hotelName: string;
  hotelImage: string;
  location: string;
  checkIn: string;
  checkOut: string;
  guests: number;
  guestName: string;
  guestEmail: string;
  pricePerNight: number;
  totalPrice: number;
  status: 'upcoming' | 'past' | 'cancelled';
  createdAt: string;
}

export const initialHotels: Hotel[] = [
  {
    id: 'h1',
    name: 'The Grand Mariner',
    location: 'Maldives',
    city: 'Malé',
    country: 'Maldives',
    price: 450,
    rating: 4.9,
    reviewCount: 342,
    image: 'https://images.unsplash.com/photo-1765978372751-aa89dc6d30e5?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    images: [
      'https://images.unsplash.com/photo-1765978372751-aa89dc6d30e5?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=1200',
      'https://images.unsplash.com/photo-1776761420553-6d3df7b8d28f?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
      'https://images.unsplash.com/photo-1744782996368-dc5b7e697f4c?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    ],
    amenities: ['WiFi', 'Pool', 'Spa', 'Restaurant', 'Bar', 'Beach Access', 'AC', 'Room Service'],
    description: 'An overwater paradise nestled in the crystal-clear waters of the Indian Ocean. The Grand Mariner offers unparalleled luxury with private villas, world-class dining, and breathtaking sunset views. Each suite is designed with floor-to-ceiling glass walls offering panoramic ocean views. Perfect for honeymoons and special occasions seeking the ultimate tropical escape.',
    type: 'beach',
    propertyType: 'resort',
    featured: true,
  },
  {
    id: 'h2',
    name: 'Urban Nest Hotel',
    location: 'New York, USA',
    city: 'New York',
    country: 'USA',
    price: 180,
    rating: 4.5,
    reviewCount: 1204,
    image: 'https://images.unsplash.com/photo-1773994788136-64d0896159e6?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    images: [
      'https://images.unsplash.com/photo-1773994788136-64d0896159e6?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=1200',
      'https://images.unsplash.com/photo-1759223198981-661cadbbff36?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
      'https://images.unsplash.com/photo-1744782996368-dc5b7e697f4c?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    ],
    amenities: ['WiFi', 'Gym', 'Restaurant', 'Bar', 'AC', 'Business Center', 'Concierge'],
    description: 'A sophisticated city retreat in the heart of Manhattan. Urban Nest Hotel blends contemporary design with warm hospitality, offering stunning skyline views and easy access to iconic landmarks. Features a rooftop terrace bar with panoramic Manhattan views and a state-of-the-art fitness center. Ideal for business travelers and urban explorers alike.',
    type: 'city',
    propertyType: 'hotel',
    featured: true,
  },
  {
    id: 'h3',
    name: 'Sunset Beach Resort',
    location: 'Bali, Indonesia',
    city: 'Bali',
    country: 'Indonesia',
    price: 220,
    rating: 4.7,
    reviewCount: 876,
    image: 'https://images.unsplash.com/photo-1776761420553-6d3df7b8d28f?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    images: [
      'https://images.unsplash.com/photo-1776761420553-6d3df7b8d28f?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=1200',
      'https://images.unsplash.com/photo-1776763019146-c1d386b81e27?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
      'https://images.unsplash.com/photo-1759223198981-661cadbbff36?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    ],
    amenities: ['WiFi', 'Pool', 'Spa', 'Restaurant', 'Beach Access', 'AC', 'Yoga', 'Water Sports'],
    description: 'Where tropical paradise meets modern luxury. Sunset Beach Resort offers stunning ocean views, infinity pools, and authentic Balinese cultural experiences. Enjoy nightly sunset ceremonies, traditional dance performances, and world-class spa treatments using local botanicals. A sanctuary that honors both nature and spirit.',
    type: 'beach',
    propertyType: 'resort',
    featured: true,
  },
  {
    id: 'h4',
    name: 'Alpine Retreat Lodge',
    location: 'Interlaken, Switzerland',
    city: 'Interlaken',
    country: 'Switzerland',
    price: 310,
    rating: 4.8,
    reviewCount: 562,
    image: 'https://images.unsplash.com/photo-1758905041300-189e736fc9f9?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    images: [
      'https://images.unsplash.com/photo-1758905041300-189e736fc9f9?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=1200',
      'https://images.unsplash.com/photo-1744782996368-dc5b7e697f4c?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
      'https://images.unsplash.com/photo-1759223198981-661cadbbff36?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    ],
    amenities: ['WiFi', 'Spa', 'Restaurant', 'Bar', 'AC', 'Ski-in/Ski-out', 'Fireplace', 'Hiking'],
    description: 'A mountain sanctuary with panoramic views of the Swiss Alps. Alpine Retreat Lodge combines rustic alpine charm with modern luxury, offering cozy fireside lounges, gourmet Swiss cuisine, and direct ski slope access. In summer, enjoy guided hiking, paragliding, and mountain biking through breathtaking scenery. A year-round mountain paradise.',
    type: 'mountain',
    propertyType: 'hotel',
    featured: false,
  },
  {
    id: 'h5',
    name: 'Budget Inn Express',
    location: 'London, UK',
    city: 'London',
    country: 'UK',
    price: 85,
    rating: 4.1,
    reviewCount: 2341,
    image: 'https://images.unsplash.com/photo-1555854877-bab0e564b8d5?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    images: [
      'https://images.unsplash.com/photo-1555854877-bab0e564b8d5?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=1200',
      'https://images.unsplash.com/photo-1773994788136-64d0896159e6?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    ],
    amenities: ['WiFi', 'AC', 'Breakfast', 'Luggage Storage'],
    description: 'Clean, comfortable, and centrally located. Budget Inn Express provides excellent value for travelers who want to experience London without overspending. Just minutes from tube stations and major attractions including the Tower of London, Tate Modern, and Borough Market. Friendly staff, spotless rooms, and all the essentials for a great city break.',
    type: 'budget',
    propertyType: 'hotel',
    featured: false,
  },
  {
    id: 'h6',
    name: 'The Meridian Spa & Hotel',
    location: 'Paris, France',
    city: 'Paris',
    country: 'France',
    price: 520,
    rating: 4.9,
    reviewCount: 428,
    image: 'https://images.unsplash.com/photo-1776763019146-c1d386b81e27?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    images: [
      'https://images.unsplash.com/photo-1776763019146-c1d386b81e27?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=1200',
      'https://images.unsplash.com/photo-1744782996368-dc5b7e697f4c?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
      'https://images.unsplash.com/photo-1759223198981-661cadbbff36?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    ],
    amenities: ['WiFi', 'Pool', 'Spa', 'Restaurant', 'Bar', 'AC', 'Room Service', 'Concierge', 'Gym'],
    description: 'Experience the pinnacle of Parisian luxury at The Meridian. Located steps from the Champs-Élysées, this legendary hotel features world-renowned thermal spa facilities, a Michelin-starred restaurant, and an iconic rooftop terrace with Eiffel Tower views. Impeccable service and Haussmann-era architecture create an unforgettable Parisian experience.',
    type: 'luxury',
    propertyType: 'hotel',
    featured: true,
  },
  {
    id: 'h7',
    name: 'Coastal Breeze Hotel',
    location: 'Barcelona, Spain',
    city: 'Barcelona',
    country: 'Spain',
    price: 195,
    rating: 4.6,
    reviewCount: 989,
    image: 'https://images.unsplash.com/photo-1776761420553-6d3df7b8d28f?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    images: [
      'https://images.unsplash.com/photo-1776761420553-6d3df7b8d28f?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=1200',
      'https://images.unsplash.com/photo-1773994788136-64d0896159e6?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    ],
    amenities: ['WiFi', 'Pool', 'Restaurant', 'Bar', 'AC', 'Beach Shuttle', 'Rooftop Terrace'],
    description: 'A vibrant Mediterranean escape in the heart of Barcelona. Coastal Breeze Hotel features a stunning rooftop pool with 360° city views, authentic Catalan cuisine, and expert concierge service. Walk to Barceloneta Beach, explore Gaudí masterpieces, and enjoy Barcelona\'s legendary nightlife — all from this perfectly positioned base.',
    type: 'city',
    propertyType: 'hotel',
    featured: false,
  },
  {
    id: 'h8',
    name: 'Metro Business Hotel',
    location: 'Tokyo, Japan',
    city: 'Tokyo',
    country: 'Japan',
    price: 160,
    rating: 4.3,
    reviewCount: 1567,
    image: 'https://images.unsplash.com/photo-1761209615187-2f4de047309b?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    images: [
      'https://images.unsplash.com/photo-1761209615187-2f4de047309b?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=1200',
      'https://images.unsplash.com/photo-1773994788136-64d0896159e6?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    ],
    amenities: ['WiFi', 'Gym', 'Restaurant', 'AC', 'Business Center', 'Laundry'],
    description: 'Where Japanese precision meets modern hospitality. Metro Business Hotel is strategically located in Shinjuku, Tokyo\'s commercial heart, offering fast Wi-Fi, state-of-the-art meeting facilities, and authentic Japanese dining. Explore Shibuya, Akihabara, and traditional temples — all within minutes of this perfectly connected property.',
    type: 'city',
    propertyType: 'hotel',
    featured: false,
  },
  {
    id: 'h9',
    name: 'Jungle Paradise Villa',
    location: 'Phuket, Thailand',
    city: 'Phuket',
    country: 'Thailand',
    price: 275,
    rating: 4.7,
    reviewCount: 643,
    image: 'https://images.unsplash.com/photo-1759223198981-661cadbbff36?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    images: [
      'https://images.unsplash.com/photo-1759223198981-661cadbbff36?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=1200',
      'https://images.unsplash.com/photo-1776761420553-6d3df7b8d28f?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
      'https://images.unsplash.com/photo-1776763019146-c1d386b81e27?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    ],
    amenities: ['WiFi', 'Pool', 'Spa', 'Restaurant', 'Beach Access', 'AC', 'Water Sports', 'Yoga'],
    description: 'Immerse yourself in tropical serenity at Jungle Paradise Villa. Seamlessly blending with Phuket\'s lush jungle, this stunning property offers private infinity pools, authentic Thai cuisine, and direct access to pristine beaches. Sunrise yoga sessions, Thai cooking classes, and expert-guided island tours make every stay extraordinary.',
    type: 'beach',
    propertyType: 'villa',
    featured: true,
  },
  {
    id: 'h10',
    name: 'The Comfort Stay',
    location: 'Amsterdam, Netherlands',
    city: 'Amsterdam',
    country: 'Netherlands',
    price: 95,
    rating: 4.2,
    reviewCount: 1890,
    image: 'https://images.unsplash.com/photo-1744782996368-dc5b7e697f4c?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    images: [
      'https://images.unsplash.com/photo-1744782996368-dc5b7e697f4c?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=1200',
      'https://images.unsplash.com/photo-1555854877-bab0e564b8d5?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=800',
    ],
    amenities: ['WiFi', 'Breakfast', 'AC', 'Bicycle Rental', 'Luggage Storage'],
    description: 'A charming canal-side hotel offering cozy Dutch hospitality at its finest. The Comfort Stay provides modern amenities, free bicycle rental to explore Amsterdam like a local, and a delicious daily breakfast. Steps from the Rijksmuseum, Anne Frank House, and Amsterdam\'s famous flower markets. Great value in a great location.',
    type: 'budget',
    propertyType: 'hotel',
    featured: false,
  },
];

export const mockBookings: Booking[] = [
  {
    id: 'b1',
    hotelId: 'h1',
    hotelName: 'The Grand Mariner',
    hotelImage: 'https://images.unsplash.com/photo-1765978372751-aa89dc6d30e5?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=400',
    location: 'Maldives',
    checkIn: '2025-05-15',
    checkOut: '2025-05-22',
    guests: 2,
    guestName: 'Alex Johnson',
    guestEmail: 'alex@example.com',
    pricePerNight: 450,
    totalPrice: 3465,
    status: 'upcoming',
    createdAt: '2025-03-10',
  },
  {
    id: 'b2',
    hotelId: 'h3',
    hotelName: 'Sunset Beach Resort',
    hotelImage: 'https://images.unsplash.com/photo-1776761420553-6d3df7b8d28f?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=400',
    location: 'Bali, Indonesia',
    checkIn: '2024-11-05',
    checkOut: '2024-11-10',
    guests: 2,
    guestName: 'Alex Johnson',
    guestEmail: 'alex@example.com',
    pricePerNight: 220,
    totalPrice: 1210,
    status: 'past',
    createdAt: '2024-10-01',
  },
  {
    id: 'b3',
    hotelId: 'h6',
    hotelName: 'The Meridian Spa & Hotel',
    hotelImage: 'https://images.unsplash.com/photo-1776763019146-c1d386b81e27?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=400',
    location: 'Paris, France',
    checkIn: '2024-08-20',
    checkOut: '2024-08-24',
    guests: 1,
    guestName: 'Alex Johnson',
    guestEmail: 'alex@example.com',
    pricePerNight: 520,
    totalPrice: 2288,
    status: 'past',
    createdAt: '2024-07-15',
  },
];

export const mockReviews = [
  {
    id: 'r1',
    name: 'Sarah Mitchell',
    initials: 'SM',
    rating: 5,
    comment: 'Absolutely stunning property. The staff went above and beyond to make our stay unforgettable. The ocean views from our villa were breathtaking — worth every penny.',
    date: 'December 2024',
  },
  {
    id: 'r2',
    name: 'James Chen',
    initials: 'JC',
    rating: 4,
    comment: 'Great location and beautiful rooms. The breakfast buffet was exceptional. Minor issue with the AC was resolved quickly by the attentive staff. Would definitely return.',
    date: 'November 2024',
  },
  {
    id: 'r3',
    name: 'Emma Rodriguez',
    initials: 'ER',
    rating: 5,
    comment: 'The perfect honeymoon destination. Every detail was thoughtfully curated — from the welcome champagne to the private sunset cruise. An experience we\'ll treasure forever.',
    date: 'October 2024',
  },
];
