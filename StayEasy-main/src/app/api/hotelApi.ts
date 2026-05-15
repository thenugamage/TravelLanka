const API_BASE = import.meta.env.VITE_API_URL ?? 'http://localhost:8000';

export interface ApiHotel {
  id: string;
  name: string;
  price: number;
  location?: string;
  city?: string;
  country?: string;
  type?: string;
  rating?: number;
  image?: string;
}

export async function fetchHotels(): Promise<ApiHotel[]> {
  const res = await fetch(`${API_BASE}/hotels`);
  if (!res.ok) throw new Error(`GET /hotels failed with status ${res.status}`);
  return res.json() as Promise<ApiHotel[]>;
}

export async function updateHotelPrice(id: string, price: number): Promise<ApiHotel> {
  const res = await fetch(`${API_BASE}/hotels/${id}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ price }),
  });
  if (!res.ok) throw new Error(`PUT /hotels/${id} failed with status ${res.status}`);
  return res.json() as Promise<ApiHotel>;
}
