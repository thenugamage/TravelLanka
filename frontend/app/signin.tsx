import React from 'react';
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
} from 'react-native';
import { useRouter, Stack } from 'expo-router';
import { Ionicons, FontAwesome } from '@expo/vector-icons';

export default function SignInScreen() {
  const router = useRouter();

  return (
    <ImageBackground
      source={require('../assets/images/signin-bg.png')}
      style={styles.backgroundImage}
      blurRadius={2} // Subtly blur the background image itself
    >
      <Stack.Screen options={{ headerShown: false }} />
      <SafeAreaView style={styles.safeArea}>
        <StatusBar barStyle="light-content" />
        
        <View style={styles.container}>
          {/* Title */}
          <Text style={styles.title}>Sign In</Text>

          {/* Glassmorphism Form Container */}
          <View style={styles.formContainer}>
            
            {/* E-mail Input */}
            <View style={styles.inputGroup}>
              <Text style={styles.inputLabel}>E-mail</Text>
              <View style={styles.inputWrapper}>
                <TextInput
                  style={styles.input}
                  placeholderTextColor="rgba(255, 255, 255, 0.5)"
                  keyboardType="email-address"
                  autoCapitalize="none"
                />
              </View>
            </View>

            {/* Password Input */}
            <View style={styles.inputGroup}>
              <Text style={styles.inputLabel}>Password</Text>
              <View style={styles.inputWrapper}>
                <TextInput
                  style={styles.input}
                  placeholderTextColor="rgba(255, 255, 255, 0.5)"
                  secureTextEntry
                />
              </View>
            </View>

            {/* Sign In Button */}
            <TouchableOpacity style={styles.signInButton}>
              <Text style={styles.signInButtonText}>Sign In</Text>
            </TouchableOpacity>

            {/* Register Link */}
            <TouchableOpacity 
              style={styles.registerLink}
              onPress={() => router.push('/signup')}
            >
              <Text style={styles.registerText}>
                Don’t have an account: <Text style={styles.registerHighlight}>Register</Text>
              </Text>
            </TouchableOpacity>

            {/* Social Logins */}
            <View style={styles.socialContainer}>
              <TouchableOpacity style={styles.socialButton}>
                <View style={styles.socialContent}>
                  <Text style={styles.socialButtonText}>Sign In with Google</Text>
                  <Image 
                    source={require('../assets/images/google-icon.png')} 
                    style={styles.googleIcon} 
                  />
                </View>
              </TouchableOpacity>

              <TouchableOpacity style={styles.socialButton}>
                <View style={styles.socialContent}>
                  <Text style={styles.socialButtonText}>Sign In with Facebook</Text>
                  <Ionicons name="logo-facebook" size={20} color="#1877F2" style={styles.socialIcon} />
                </View>
              </TouchableOpacity>
            </View>

          </View>

          {/* Back Button */}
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
  backgroundImage: {
    flex: 1,
    width: '100%',
    height: '100%',
  },
  safeArea: {
    flex: 1,
  },
  loadingContainer: {
    flex: 1,
    backgroundColor: '#000',
  },
  container: {
    flex: 1,
    alignItems: 'center',
    justifyContent: 'center',
    paddingHorizontal: 20,
  },
  title: {
    fontFamily: 'RemachineScript',
    fontSize: 55,
    color: '#000000', // Matches the dark script title in mockup
    marginBottom: 30,
  },
  formContainer: {
    width: '100%',
    backgroundColor: 'rgba(0, 0, 0, 0.55)', // Dark glass effect
    borderRadius: 40,
    paddingVertical: 40,
    paddingHorizontal: 30,
    alignItems: 'center',
    borderWidth: 1,
    borderColor: 'rgba(255, 255, 255, 0.1)',
  },
  inputGroup: {
    width: '100%',
    marginBottom: 25,
  },
  inputLabel: {
    color: '#FFFFFF',
    fontSize: 18,
    textAlign: 'center',
    marginBottom: 10,
    fontWeight: '500',
  },
  inputWrapper: {
    width: '100%',
    height: 50,
    backgroundColor: 'rgba(255, 255, 255, 0.25)', // Semi-transparent glass input
    borderRadius: 25,
    paddingHorizontal: 20,
    justifyContent: 'center',
    borderWidth: 1,
    borderColor: 'rgba(255, 255, 255, 0.3)',
  },
  input: {
    color: '#FFFFFF',
    fontSize: 16,
  },
  signInButton: {
    backgroundColor: '#A8F4AC', // Matching green from mockup
    paddingVertical: 12,
    paddingHorizontal: 40,
    borderRadius: 25,
    marginTop: 10,
    marginBottom: 20,
  },
  signInButtonText: {
    color: '#000000',
    fontSize: 16,
    fontWeight: '700',
  },
  registerLink: {
    marginBottom: 30,
  },
  registerText: {
    color: '#FFFFFF',
    fontSize: 14,
  },
  registerHighlight: {
    color: '#1FD4C5', // Matching teal from mockup
    fontWeight: '700',
  },
  socialContainer: {
    width: '100%',
    gap: 15,
  },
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
  socialContent: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
  },
  socialButtonText: {
    color: '#FFFFFF',
    fontSize: 15,
    fontWeight: '600',
    marginRight: 10,
  },
  googleIcon: {
    width: 22,
    height: 22,
  },
  socialIcon: {
    marginLeft: 0,
  },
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
  backButtonText: {
    color: '#FFFFFF',
    fontSize: 14,
    fontWeight: '600',
  },
});
