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
  Keyboard,
  TouchableWithoutFeedback,
  KeyboardAvoidingView,
  Platform,
} from 'react-native';
import { useRouter, Stack } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
export default function SignUpScreen() {
  const router = useRouter();

  return (
    <ImageBackground
      source={require('../assets/images/signup-bg.png')}
      style={styles.backgroundImage}
      blurRadius={1}
    >
      <Stack.Screen options={{ headerShown: false }} />
      <TouchableWithoutFeedback onPress={Keyboard.dismiss}>
        <SafeAreaView style={styles.safeArea}>
          <StatusBar barStyle="light-content" />
          
          <KeyboardAvoidingView 
            behavior={Platform.OS === 'ios' ? 'padding' : 'height'}
            style={styles.container}
          >
            <View style={styles.innerContainer}>
              {/* Title */}
              <Text style={styles.title}>Sign Up</Text>

              {/* Glassmorphism Form Container */}
              <View style={styles.formContainer}>
                
                {/* E-mail Input */}
                <View style={styles.inputGroup}>
                  <Text style={styles.inputLabel}>E-mail</Text>
                  <View style={styles.inputWrapper}>
                    <TextInput
                      style={styles.input}
                      placeholder="youremail@email.com"
                      placeholderTextColor="rgba(255, 255, 255, 0.4)"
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
                      placeholderTextColor="rgba(255, 255, 255, 0.4)"
                      secureTextEntry
                    />
                  </View>
                </View>

                {/* Confirm Password Input */}
                <View style={styles.inputGroup}>
                  <Text style={styles.inputLabel}>Confirm Password</Text>
                  <View style={styles.inputWrapper}>
                    <TextInput
                      style={styles.input}
                      placeholderTextColor="rgba(255, 255, 255, 0.4)"
                      secureTextEntry
                    />
                  </View>
                </View>

                {/* Phone Number Input */}
                <View style={styles.inputGroup}>
                  <Text style={styles.inputLabel}>Phone Number</Text>
                  <View style={[styles.inputWrapper, styles.phoneInputWrapper]}>
                    <View style={styles.flagContainer}>
                      <Image 
                        source={require('../assets/images/Sri Lanka flag.png')} 
                        style={styles.flagIcon} 
                      />
                      <Ionicons name="chevron-down" size={12} color="#4ADE80" style={styles.dropdownIcon} />
                    </View>
                    <Text style={styles.countryCode}>+94</Text>
                    <TextInput
                      style={[styles.input, styles.phoneInput]}
                      placeholder="771929396"
                      placeholderTextColor="rgba(255, 255, 255, 0.4)"
                      keyboardType="phone-pad"
                    />
                  </View>
                </View>

                {/* Sign Up Button */}
                <TouchableOpacity style={styles.signUpButton}>
                  <Text style={styles.signUpButtonText}>Sign Up</Text>
                </TouchableOpacity>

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
          </KeyboardAvoidingView>
        </SafeAreaView>
      </TouchableWithoutFeedback>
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
  },
  innerContainer: {
    flex: 1,
    alignItems: 'center',
    justifyContent: 'center',
    paddingHorizontal: 20,
  },
  title: {
    fontFamily: 'RemachineScript',
    fontSize: 55,
    color: '#000000',
    marginBottom: 20,
  },
  formContainer: {
    width: '100%',
    backgroundColor: 'rgba(0, 0, 0, 0.55)',
    borderRadius: 40,
    paddingVertical: 35,
    paddingHorizontal: 25,
    alignItems: 'center',
    borderWidth: 1,
    borderColor: 'rgba(255, 255, 255, 0.1)',
  },
  inputGroup: {
    width: '100%',
    marginBottom: 20,
  },
  inputLabel: {
    color: '#FFFFFF',
    fontSize: 18,
    textAlign: 'center',
    marginBottom: 8,
    fontWeight: '500',
  },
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
  phoneInputWrapper: {
    flexDirection: 'row',
    alignItems: 'center',
    paddingHorizontal: 12,
  },
  flagContainer: {
    flexDirection: 'row',
    alignItems: 'center',
    marginRight: 8,
  },
  flagIcon: {
    width: 28,
    height: 20,
    borderRadius: 2,
  },
  dropdownIcon: {
    marginLeft: 4,
  },
  countryCode: {
    color: '#FFFFFF',
    fontSize: 16,
    marginRight: 10,
    fontWeight: '600',
  },
  input: {
    color: '#FFFFFF',
    fontSize: 16,
    flex: 1,
  },
  phoneInput: {
    paddingLeft: 0,
  },
  signUpButton: {
    backgroundColor: '#A8F4AC',
    paddingVertical: 12,
    paddingHorizontal: 40,
    borderRadius: 25,
    marginTop: 15,
    shadowColor: '#A8F4AC',
    shadowOffset: { width: 0, height: 0 },
    shadowOpacity: 0.8,
    shadowRadius: 10,
    elevation: 10,
  },
  signUpButtonText: {
    color: '#000000',
    fontSize: 16,
    fontWeight: '700',
  },
  backButton: {
    flexDirection: 'row',
    backgroundColor: 'rgba(0, 0, 0, 0.7)',
    paddingVertical: 8,
    paddingHorizontal: 20,
    borderRadius: 20,
    alignItems: 'center',
    marginTop: 35,
    gap: 8,
  },
  backButtonText: {
    color: '#FFFFFF',
    fontSize: 14,
    fontWeight: '600',
  },
});
