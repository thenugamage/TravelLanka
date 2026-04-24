import React, { useState, useEffect } from 'react';
import {
  StyleSheet,
  Text,
  View,
  TextInput,
  TouchableOpacity,
  ImageBackground,
  SafeAreaView,
  StatusBar,
  Image,
  ActivityIndicator,
} from 'react-native';
import { useRouter, Stack } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import * as WebBrowser from 'expo-web-browser';
import * as Google from 'expo-auth-session/providers/google';
import * as Facebook from 'expo-auth-session/providers/facebook';
import { loginUser } from '../services/api';
import { setToken, setUser } from '../services/auth-store';

WebBrowser.maybeCompleteAuthSession();

// iOS client — bundle ID set to host.exp.Exponent so it works in Expo Go
const GOOGLE_IOS_CLIENT_ID = '250328835859-8r99umhhhh5itr4vmkgt19j5t5pgo4mf.apps.googleusercontent.com';
const GOOGLE_WEB_CLIENT_ID = '250328835859-ll6kbjfnh0mrv6u63lp1ddkmgh42nfv0.apps.googleusercontent.com';
const FACEBOOK_APP_ID = '1424586962755498';

export default function SignInScreen() {
  const router = useRouter();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  // Google — iOS client uses reversed client ID scheme via ASWebAuthenticationSession (no custom redirectUri needed)
  const [googleRequest, googleResponse, googlePrompt] = Google.useAuthRequest({
    iosClientId: GOOGLE_IOS_CLIENT_ID,
    webClientId: GOOGLE_WEB_CLIENT_ID,
  });

  // Facebook — public_profile only
  const [fbRequest, fbResponse, fbPrompt] = Facebook.useAuthRequest({
    clientId: FACEBOOK_APP_ID,
    scopes: ['public_profile'],
  });

  // Handle Google response
  useEffect(() => {
    if (googleResponse?.type === 'success') {
      const token = googleResponse.authentication?.accessToken;
      if (token) fetchGoogleUser(token);
    }
  }, [googleResponse]);

  // Handle Facebook response
  useEffect(() => {
    if (fbResponse?.type === 'success') {
      const { authentication } = fbResponse;
      if (authentication?.accessToken) {
        fetchFacebookUser(authentication.accessToken);
      }
    }
  }, [fbResponse]);

  const fetchGoogleUser = async (accessToken: string) => {
    setLoading(true);
    try {
      const res = await fetch('https://www.googleapis.com/userinfo/v2/me', {
        headers: { Authorization: `Bearer ${accessToken}` },
      });
      const userInfo = await res.json();
      setUser({ email: userInfo.email, name: userInfo.name, source: 'google' });
      setToken('google-' + accessToken.slice(0, 20));
      router.replace('/(tabs)/explore');
    } catch {
      setError('Google sign in failed. Please try again.');
    } finally {
      setLoading(false);
    }
  };

  const fetchFacebookUser = async (accessToken: string) => {
    setLoading(true);
    try {
      const res = await fetch(
        `https://graph.facebook.com/me?fields=id,name,email&access_token=${accessToken}`
      );
      const userInfo = await res.json();
      setUser({ email: userInfo.email || '', name: userInfo.name, source: 'facebook' });
      setToken('facebook-' + accessToken.slice(0, 20));
      router.replace('/(tabs)/explore');
    } catch {
      setError('Facebook sign in failed. Please try again.');
    } finally {
      setLoading(false);
    }
  };

  const handleSignIn = async () => {
    if (!email || !password) {
      setError('Please enter your email and password.');
      return;
    }
    setError('');
    setLoading(true);
    try {
      const result = await loginUser(email, password);
      setToken(result.access_token);
      setUser({ email, source: 'email' });
      router.replace('/(tabs)/explore');
    } catch (e: any) {
      setError(e.message || 'Sign in failed. Please try again.');
    } finally {
      setLoading(false);
    }
  };

  return (
    <ImageBackground
      source={require('../assets/images/signin-bg.png')}
      style={styles.backgroundImage}
      blurRadius={2}
    >
      <Stack.Screen options={{ headerShown: false }} />
      <SafeAreaView style={styles.safeArea}>
        <StatusBar barStyle="light-content" />

        <View style={styles.container}>
          <Text style={styles.title}>Sign In</Text>

          <View style={styles.formContainer}>

            <View style={styles.inputGroup}>
              <Text style={styles.inputLabel}>E-mail</Text>
              <View style={styles.inputWrapper}>
                <TextInput
                  style={styles.input}
                  placeholderTextColor="rgba(255, 255, 255, 0.5)"
                  keyboardType="email-address"
                  autoCapitalize="none"
                  value={email}
                  onChangeText={setEmail}
                />
              </View>
            </View>

            <View style={styles.inputGroup}>
              <Text style={styles.inputLabel}>Password</Text>
              <View style={styles.inputWrapper}>
                <TextInput
                  style={styles.input}
                  placeholderTextColor="rgba(255, 255, 255, 0.5)"
                  secureTextEntry
                  value={password}
                  onChangeText={setPassword}
                />
              </View>
            </View>

            {error ? <Text style={styles.errorText}>{error}</Text> : null}

            <TouchableOpacity style={styles.signInButton} onPress={handleSignIn} disabled={loading}>
              {loading ? (
                <ActivityIndicator color="#000000" />
              ) : (
                <Text style={styles.signInButtonText}>Sign In</Text>
              )}
            </TouchableOpacity>

            <TouchableOpacity
              style={styles.registerLink}
              onPress={() => router.push('/signup')}
            >
              <Text style={styles.registerText}>
                Don't have an account: <Text style={styles.registerHighlight}>Register</Text>
              </Text>
            </TouchableOpacity>

            {/* Social Logins */}
            <View style={styles.socialContainer}>
              <TouchableOpacity
                style={styles.socialButton}
                disabled={!googleRequest || loading}
                onPress={() => googlePrompt()}
              >
                <View style={styles.socialContent}>
                  <Text style={styles.socialButtonText}>Sign In with Google</Text>
                  <Image
                    source={require('../assets/images/google-icon.png')}
                    style={styles.googleIcon}
                  />
                </View>
              </TouchableOpacity>

              <TouchableOpacity
                style={styles.socialButton}
                disabled={!fbRequest || loading}
                onPress={() => fbPrompt()}
              >
                <View style={styles.socialContent}>
                  <Text style={styles.socialButtonText}>Sign In with Facebook</Text>
                  <Ionicons name="logo-facebook" size={20} color="#1877F2" style={styles.socialIcon} />
                </View>
              </TouchableOpacity>
            </View>

          </View>

          <TouchableOpacity
            style={styles.backButton}
            onPress={() => router.back()}
          >
            <Ionicons name="arrow-back" size={16} color="#FFFFFF" />
            <Text style={styles.backButtonText}>Back</Text>
          </TouchableOpacity>
        </View>
      </SafeAreaView>
    </ImageBackground>
  );
}

const styles = StyleSheet.create({
  backgroundImage: { flex: 1, width: '100%', height: '100%' },
  safeArea: { flex: 1 },
  loadingContainer: { flex: 1, backgroundColor: '#000' },
  container: { flex: 1, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 20 },
  title: { fontFamily: 'RemachineScript', fontSize: 55, color: '#000000', marginBottom: 30 },
  formContainer: {
    width: '100%',
    backgroundColor: 'rgba(0, 0, 0, 0.55)',
    borderRadius: 40,
    paddingVertical: 40,
    paddingHorizontal: 30,
    alignItems: 'center',
    borderWidth: 1,
    borderColor: 'rgba(255, 255, 255, 0.1)',
  },
  inputGroup: { width: '100%', marginBottom: 25 },
  inputLabel: { color: '#FFFFFF', fontSize: 18, textAlign: 'center', marginBottom: 10, fontWeight: '500' },
  inputWrapper: {
    width: '100%',
    height: 50,
    backgroundColor: 'rgba(255, 255, 255, 0.25)',
    borderRadius: 25,
    paddingHorizontal: 20,
    justifyContent: 'center',
    borderWidth: 1,
    borderColor: 'rgba(255, 255, 255, 0.3)',
  },
  input: { color: '#FFFFFF', fontSize: 16 },
  errorText: { color: '#FF6B6B', fontSize: 13, textAlign: 'center', marginBottom: 10, width: '100%' },
  signInButton: {
    backgroundColor: '#A8F4AC',
    paddingVertical: 12,
    paddingHorizontal: 40,
    borderRadius: 25,
    marginTop: 10,
    marginBottom: 20,
    minWidth: 120,
    alignItems: 'center',
  },
  signInButtonText: { color: '#000000', fontSize: 16, fontWeight: '700' },
  registerLink: { marginBottom: 30 },
  registerText: { color: '#FFFFFF', fontSize: 14 },
  registerHighlight: { color: '#1FD4C5', fontWeight: '700' },
  socialContainer: { width: '100%', gap: 15 },
  socialButton: {
    width: '100%',
    height: 50,
    borderRadius: 25,
    borderWidth: 1,
    borderColor: 'rgba(255, 255, 255, 0.6)',
    backgroundColor: 'rgba(0, 0, 0, 0.2)',
    justifyContent: 'center',
    alignItems: 'center',
  },
  socialContent: { flexDirection: 'row', alignItems: 'center', justifyContent: 'center' },
  socialButtonText: { color: '#FFFFFF', fontSize: 15, fontWeight: '600', marginRight: 10 },
  googleIcon: { width: 22, height: 22 },
  socialIcon: { marginLeft: 0 },
  backButton: {
    flexDirection: 'row',
    backgroundColor: 'rgba(0, 0, 0, 0.7)',
    paddingVertical: 8,
    paddingHorizontal: 20,
    borderRadius: 20,
    alignItems: 'center',
    marginTop: 40,
    gap: 8,
  },
  backButtonText: { color: '#FFFFFF', fontSize: 14, fontWeight: '600' },
});
