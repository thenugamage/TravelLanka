import React, { useEffect, useState } from 'react';
import {
  StyleSheet,
  Text,
  View,
  TouchableOpacity,
  ImageBackground,
  SafeAreaView,
  StatusBar,
  ScrollView,
  Image,
} from 'react-native';
import { useRouter } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { getUser, getToken, clearAuth } from '../../services/auth-store';
import { API_BASE_URL } from '../../services/api';

type UserProfile = { email: string; full_name?: string };

const FEATURES = [
  { icon: 'map-outline', label: 'Plan a Trip', color: '#3b82f6', soon: false },
  { icon: 'compass-outline', label: 'Destinations', color: '#1FD4C5', soon: true },
  { icon: 'calendar-outline', label: 'My Itineraries', color: '#A8F4AC', soon: true },
  { icon: 'chatbubble-ellipses-outline', label: 'AI Assistant', color: '#f59e0b', soon: true },
];

export default function HomeScreen() {
  const router = useRouter();
  const [profile, setProfile] = useState<UserProfile | null>(null);

  useEffect(() => {
    const stored = getUser();
    if (stored) {
      setProfile({ email: stored.email, full_name: stored.name });
      return;
    }
    const token = getToken();
    if (token) {
      fetch(`${API_BASE_URL}/auth/me`, {
        headers: { Authorization: `Bearer ${token}` },
      })
        .then((r) => r.json())
        .then((data) => setProfile(data))
        .catch(() => {});
    }
  }, []);

  const handleSignOut = () => {
    clearAuth();
    router.replace('/');
  };

  const displayName = profile?.full_name || profile?.email?.split('@')[0] || 'Traveller';

  return (
    <ImageBackground
      source={require('../../assets/images/signup-bg.png')}
      style={styles.bg}
      blurRadius={3}
    >
      <StatusBar barStyle="light-content" />
      <SafeAreaView style={styles.safe}>
        <ScrollView contentContainerStyle={styles.scroll} showsVerticalScrollIndicator={false}>

          {/* Header */}
          <View style={styles.header}>
            <Image source={require('../../assets/images/logo.png')} style={styles.logo} />
            <TouchableOpacity style={styles.signOutBtn} onPress={handleSignOut}>
              <Ionicons name="log-out-outline" size={20} color="#fff" />
              <Text style={styles.signOutText}>Sign Out</Text>
            </TouchableOpacity>
          </View>

          {/* Welcome card */}
          <View style={styles.welcomeCard}>
            <Text style={styles.greeting}>Welcome back,</Text>
            <Text style={styles.userName}>{displayName}</Text>
            {profile?.email && (
              <View style={styles.emailRow}>
                <Ionicons name="checkmark-circle" size={16} color="#A8F4AC" />
                <Text style={styles.emailText}>{profile.email}</Text>
              </View>
            )}
          </View>

          {/* Plan Trip CTA */}
          <TouchableOpacity style={styles.ctaCard} activeOpacity={0.85}>
            <View style={styles.ctaContent}>
              <Ionicons name="airplane" size={32} color="#fff" />
              <View style={styles.ctaText}>
                <Text style={styles.ctaTitle}>Plan Your Sri Lanka Trip</Text>
                <Text style={styles.ctaSubtitle}>Tell our AI where you want to go</Text>
              </View>
              <Ionicons name="chevron-forward" size={22} color="#A8F4AC" />
            </View>
          </TouchableOpacity>

          {/* Feature grid */}
          <Text style={styles.sectionTitle}>Explore Features</Text>
          <View style={styles.grid}>
            {FEATURES.map((f) => (
              <TouchableOpacity key={f.label} style={styles.featureCard} activeOpacity={0.8}>
                <Ionicons name={f.icon as any} size={30} color={f.color} />
                <Text style={styles.featureLabel}>{f.label}</Text>
                {f.soon && (
                  <View style={styles.soonBadge}>
                    <Text style={styles.soonText}>Soon</Text>
                  </View>
                )}
              </TouchableOpacity>
            ))}
          </View>

          {/* Auth status banner */}
          <View style={styles.statusBanner}>
            <Ionicons name="shield-checkmark" size={18} color="#A8F4AC" />
            <Text style={styles.statusText}>Authenticated via JWT  •  TravelLanka API</Text>
          </View>

        </ScrollView>
      </SafeAreaView>
    </ImageBackground>
  );
}

const styles = StyleSheet.create({
  bg: { flex: 1 },
  safe: { flex: 1 },
  scroll: { paddingHorizontal: 20, paddingBottom: 40 },

  header: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    marginTop: 12,
    marginBottom: 20,
  },
  logo: { width: 48, height: 48, borderRadius: 12 },
  signOutBtn: {
    flexDirection: 'row',
    alignItems: 'center',
    backgroundColor: 'rgba(0,0,0,0.5)',
    paddingVertical: 8,
    paddingHorizontal: 14,
    borderRadius: 20,
    gap: 6,
  },
  signOutText: { color: '#fff', fontSize: 13, fontWeight: '600' },

  welcomeCard: {
    backgroundColor: 'rgba(0,0,0,0.55)',
    borderRadius: 24,
    padding: 24,
    marginBottom: 16,
    borderWidth: 1,
    borderColor: 'rgba(255,255,255,0.12)',
  },
  greeting: { color: 'rgba(255,255,255,0.7)', fontSize: 16 },
  userName: {
    color: '#fff',
    fontSize: 28,
    fontFamily: 'RemachineScript',
    marginTop: 2,
    marginBottom: 10,
  },
  emailRow: { flexDirection: 'row', alignItems: 'center', gap: 6 },
  emailText: { color: '#A8F4AC', fontSize: 13 },

  ctaCard: {
    backgroundColor: '#3b82f6',
    borderRadius: 20,
    padding: 20,
    marginBottom: 24,
  },
  ctaContent: { flexDirection: 'row', alignItems: 'center', gap: 14 },
  ctaText: { flex: 1 },
  ctaTitle: { color: '#fff', fontSize: 17, fontWeight: '700' },
  ctaSubtitle: { color: 'rgba(255,255,255,0.75)', fontSize: 13, marginTop: 2 },

  sectionTitle: {
    color: '#fff',
    fontSize: 18,
    fontWeight: '700',
    marginBottom: 14,
  },
  grid: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 12,
    marginBottom: 24,
  },
  featureCard: {
    width: '47%',
    backgroundColor: 'rgba(0,0,0,0.5)',
    borderRadius: 18,
    padding: 18,
    alignItems: 'center',
    gap: 8,
    borderWidth: 1,
    borderColor: 'rgba(255,255,255,0.1)',
  },
  featureLabel: { color: '#fff', fontSize: 14, fontWeight: '600', textAlign: 'center' },
  soonBadge: {
    backgroundColor: 'rgba(168,244,172,0.2)',
    borderRadius: 8,
    paddingHorizontal: 8,
    paddingVertical: 2,
  },
  soonText: { color: '#A8F4AC', fontSize: 10, fontWeight: '700' },

  statusBanner: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 8,
    backgroundColor: 'rgba(0,0,0,0.4)',
    borderRadius: 14,
    padding: 12,
  },
  statusText: { color: 'rgba(255,255,255,0.6)', fontSize: 12 },
});
