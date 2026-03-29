import React, { useEffect } from 'react';
import { StyleSheet, View, Image, Text, Animated } from 'react-native';
import Reanimated, { 
  useSharedValue, 
  useAnimatedStyle, 
  withTiming, 
  withDelay,
  runOnJS 
} from 'react-native-reanimated';

interface AnimatedSplashScreenProps {
  onAnimationComplete: () => void;
}

export default function AnimatedSplashScreen({ onAnimationComplete }: AnimatedSplashScreenProps) {
  const logoScale = useSharedValue(0.7);
  const logoOpacity = useSharedValue(0);
  const textOpacity = useSharedValue(0);

  useEffect(() => {
    // Start Logo Animation (Scale up and Fade in)
    logoScale.value = withTiming(1, { duration: 2500 });
    logoOpacity.value = withTiming(1, { duration: 2000 });

    // Fade in text after a short delay
    textOpacity.value = withDelay(
      1500,
      withTiming(1, { duration: 2000 })
    );

    // Final Fade out of the entire splash screen after 5 seconds
    const timer = setTimeout(() => {
        onAnimationComplete();
    }, 5000);

    return () => clearTimeout(timer);
  }, []);

  const animatedLogoStyle = useAnimatedStyle(() => {
    return {
      transform: [{ scale: logoScale.value }],
      opacity: logoOpacity.value,
    };
  });

  const animatedTextStyle = useAnimatedStyle(() => {
    return {
      opacity: textOpacity.value,
    };
  });

  return (
    <View style={styles.container}>
      <View style={styles.content}>
        <Reanimated.View style={[styles.logoContainer, animatedLogoStyle]}>
          <Image
            source={require('../assets/images/logo.png')}
            style={styles.logo}
            resizeMode="contain"
          />
        </Reanimated.View>
        
        <Reanimated.View style={[styles.textContainer, animatedTextStyle]}>
          <Text style={styles.tagline}>Discover the Wonders...</Text>
        </Reanimated.View>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    ...StyleSheet.absoluteFillObject,
    backgroundColor: '#3b82f6', // Brand Blue
    zIndex: 9999, // Ensure it's on top of everything
    alignItems: 'center',
    justifyContent: 'center',
  },
  content: {
    alignItems: 'center',
  },
  logoContainer: {
    width: 280,
    height: 180,
    alignItems: 'center',
    justifyContent: 'center',
  },
  logo: {
    width: '100%',
    height: '100%',
  },
  textContainer: {
    marginTop: -10,
  },
  tagline: {
    fontFamily: 'RemachineScript',
    fontSize: 24,
    color: '#FFFFFF',
    opacity: 0.8,
  },
});
