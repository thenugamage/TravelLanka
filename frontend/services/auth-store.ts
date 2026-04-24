export type AuthUser = {
  email: string;
  name?: string;
  source: 'email' | 'google' | 'facebook';
};

let _token: string | null = null;
let _user: AuthUser | null = null;

export const setToken = (token: string) => { _token = token; };
export const getToken = () => _token;

export const setUser = (user: AuthUser) => { _user = user; };
export const getUser = () => _user;

export const clearAuth = () => { _token = null; _user = null; };
