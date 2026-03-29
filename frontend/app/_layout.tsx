import { DarkTheme, DefaultTheme, ThemeProvider } from '@react-navigation/native';
import { Stack } from 'expo-router';
import { StatusBar } from 'expo-status-bar';
import 'react-native-reanimated';
import { useCallback, useEffect, useState } from 'react';
import * as SplashScreen from 'expo-splash-screen';
import { useFonts } from 'expo-font';
import { View } from 'react-native';

import { useColorScheme } from '@/hooks/use-color-scheme';
import AnimatedSplashScreen from '../components/AnimatedSplashScreen';

// Prevent the splash screen from auto-hiding while we load resources
SplashScreen.preventAutoHideAsync();

export const unstable_settings = {
  anchor: '(tabs)',
};

export default function RootLayout() {
  const colorScheme = useColorScheme();
  const [appIsReady, setAppIsReady] = useState(false);
  const [animationComplete, setAnimationComplete] = useState(false);

  // Load fonts at the root level
  const [fontsLoaded] = useFonts({
    RemachineScript: require('../assets/fonts/RemachineScript.ttf'),
  });

  useEffect(() => {
    async function prepare() {
      try {
        // Pre-load anything else here if needed
      } catch (e) {
        console.warn(e);
      } finally {
        if (fontsLoaded) {
          setAppIsReady(true);
        }
      }
    }

    prepare();
  }, [fontsLoaded]);

  const onLayoutRootView = useCallback(async () => {
    if (appIsReady) {
      // Hide the native splash screen as the app is ready to render
      await SplashScreen.hideAsync();
    }
  }, [appIsReady]);

  if (!appIsReady) {
    return null;
  }

  return (
    <ThemeProvider value={colorScheme === 'dark' ? DarkTheme : DefaultTheme}>
      <View style={{ flex: 1 }} onLayout={onLayoutRootView}>
        <Stack>
          <Stack.Screen name="(tabs)" options={{ headerShown: false }} />
          <Stack.Screen name="signin" options={{ headerShown: false }} />
          <Stack.Screen name="signup" options={{ headerShown: false }} />
          <Stack.Screen name="modal" options={{ presentation: 'modal', title: 'Modal' }} />
        </Stack>
        
        {/* Render our custom animated splash screen until it signals completion */}
        {!animationComplete && (
          <AnimatedSplashScreen 
            onAnimationComplete={() => setAnimationComplete(true)} 
          />
        )}
        
        <StatusBar style="auto" />
      </View>
    </ThemeProvider>
  );
}
