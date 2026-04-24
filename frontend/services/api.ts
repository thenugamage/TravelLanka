// Android emulator: 10.0.2.2  |  iOS simulator: localhost  |  Physical device: your LAN IP
export const API_BASE_URL = 'http://192.168.1.4:8000';

async function parseResponse(response: Response) {
  const text = await response.text();
  try {
    return JSON.parse(text);
  } catch {
    throw new Error(`Server error (${response.status}): ${text.slice(0, 150)}`);
  }
}

export async function registerUser(email: string, password: string) {
  const response = await fetch(`${API_BASE_URL}/auth/register`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  const data = await parseResponse(response);
  if (!response.ok) throw new Error(data.detail || 'Registration failed');
  return data;
}

export async function loginUser(email: string, password: string): Promise<{ access_token: string; token_type: string }> {
  const response = await fetch(`${API_BASE_URL}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: `username=${encodeURIComponent(email)}&password=${encodeURIComponent(password)}`,
  });
  const data = await parseResponse(response);
  if (!response.ok) throw new Error(data.detail || 'Login failed');
  return data;
}
