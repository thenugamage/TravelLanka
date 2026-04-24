import React, { useRef, useState, useEffect } from 'react';
import {
  StyleSheet,
  Text,
  View,
  TextInput,
  TouchableOpacity,
  ImageBackground,
  SafeAreaView,
  StatusBar,
  Keyboard,
  TouchableWithoutFeedback,
  KeyboardAvoidingView,
  Platform,
  Modal
} from 'react-native';
import { useRouter, Stack } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';

export default function VerificationScreen() {
  const router = useRouter();

  const [phoneCode, setPhoneCode] = useState(['', '', '', '']);
  const [emailCode, setEmailCode] = useState(['', '', '', '']);

  const phoneInputs = useRef<Array<TextInput | null>>([]);
  const emailInputs = useRef<Array<TextInput | null>>([]);

  const [showPhoneInfo, setShowPhoneInfo] = useState(false);
  const [showEmailInfo, setShowEmailInfo] = useState(false);

  const [phoneTimer, setPhoneTimer] = useState<number | null>(null);
  const [emailTimer, setEmailTimer] = useState<number | null>(null);

  // Consider an error state for demonstration if codes are filled.
  const isPhoneError = false; // Could be toggled based on validation
  const isEmailError = false;

  useEffect(() => {
    let interval: ReturnType<typeof setInterval>;
    if (phoneTimer !== null && phoneTimer > 0) {
      interval = setInterval(() => {
        setPhoneTimer((prev) => (prev !== null ? prev - 1 : null));
      }, 1000);
    } else if (phoneTimer === 0) {
      // allow send again
    }
    return () => clearInterval(interval);
  }, [phoneTimer]);

  useEffect(() => {
    let interval: ReturnType<typeof setInterval>;
    if (emailTimer !== null && emailTimer > 0) {
      interval = setInterval(() => {
        setEmailTimer((prev) => (prev !== null ? prev - 1 : null));
      }, 1000);
    } else if (emailTimer === 0) {
      // allow send again
    }
    return () => clearInterval(interval);
  }, [emailTimer]);

  const handlePhoneCodeChange = (text: string, index: number) => {
    const newCode = [...phoneCode];
    newCode[index] = text;
    setPhoneCode(newCode);

    if (text && index < 3) {
      phoneInputs.current[index + 1]?.focus();
    }
  };

  const handleEmailCodeChange = (text: string, index: number) => {
    const newCode = [...emailCode];
    newCode[index] = text;
    setEmailCode(newCode);

    if (text && index < 3) {
      emailInputs.current[index + 1]?.focus();
    }
  };

  const handleReceivePhoneCode = () => {
    setPhoneTimer(59);
  };

  const handleReceiveEmailCode = () => {
    setEmailTimer(59);
  };

  return (
    <ImageBackground
      source={require('../assets/images/verfication-page.png')}
      style={styles.backgroundImage}
      blurRadius={0}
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
              <Text style={styles.title}>Verification</Text>

              {/* Glassmorphism Form Container */}
              <View style={styles.formContainer}>
                
                {/* Phone Number Verification */}
                <View style={styles.sectionContainer}>
                  <View style={styles.sectionHeader}>
                    <Text style={styles.sectionTitle}>Verify Phone Number</Text>
                    <TouchableOpacity onPress={() => setShowPhoneInfo(true)}>
                      <Ionicons name="information-circle-outline" size={18} color="#FFFFFF" />
                    </TouchableOpacity>
                  </View>
                  
                  <View style={styles.otpRow}>
                    {phoneCode.map((digit, index) => (
                      <View 
                        key={`phone-${index}`} 
                        style={[
                          styles.otpInputContainer,
                          isPhoneError ? styles.otpInputError : null
                        ]}
                      >
                        <TextInput
                          ref={(el) => { phoneInputs.current[index] = el; }}
                          style={styles.otpInput}
                          keyboardType="number-pad"
                          maxLength={1}
                          value={digit}
                          onChangeText={(text) => handlePhoneCodeChange(text, index)}
                          placeholder={''}
                          placeholderTextColor="rgba(0,0,0,0.3)"
                        />
                      </View>
                    ))}
                  </View>

                  {phoneTimer === null && (
                    <TouchableOpacity style={styles.receiveCodeButton} onPress={handleReceivePhoneCode}>
                      <Text style={styles.receiveCodeText}>Receive code</Text>
                    </TouchableOpacity>
                  )}
                  {phoneTimer !== null && phoneTimer > 0 && (
                    <View style={styles.receiveCodeButton}>
                      <Text style={styles.receiveCodeText}>00:{phoneTimer < 10 ? `0${phoneTimer}` : phoneTimer}</Text>
                    </View>
                  )}
                  {phoneTimer === 0 && (
                    <TouchableOpacity style={styles.receiveCodeButton} onPress={handleReceivePhoneCode}>
                      <Text style={styles.receiveCodeText}>Send Again</Text>
                    </TouchableOpacity>
                  )}
                </View>

                {/* Email Verification */}
                <View style={styles.sectionContainer}>
                  <View style={styles.sectionHeader}>
                    <Text style={styles.sectionTitle}>Verify Email</Text>
                    <TouchableOpacity onPress={() => setShowEmailInfo(true)}>
                      <Ionicons name="information-circle-outline" size={18} color="#FFFFFF" />
                    </TouchableOpacity>
                  </View>
                  
                  <View style={styles.otpRow}>
                    {emailCode.map((digit, index) => (
                      <View 
                        key={`email-${index}`} 
                        style={[
                          styles.otpInputContainer,
                          isEmailError ? styles.otpInputError : null
                        ]}
                      >
                        <TextInput
                          ref={(el) => { emailInputs.current[index] = el; }}
                          style={styles.otpInput}
                          keyboardType="number-pad"
                          maxLength={1}
                          value={digit}
                          onChangeText={(text) => handleEmailCodeChange(text, index)}
                          placeholder={''}
                          placeholderTextColor="rgba(0,0,0,0.3)"
                        />
                      </View>
                    ))}
                  </View>

                  {emailTimer === null && (
                    <TouchableOpacity style={styles.receiveCodeButton} onPress={handleReceiveEmailCode}>
                      <Text style={styles.receiveCodeText}>Receive code</Text>
                    </TouchableOpacity>
                  )}
                  {emailTimer !== null && emailTimer > 0 && (
                    <View style={styles.receiveCodeButton}>
                      <Text style={styles.receiveCodeText}>00:{emailTimer < 10 ? `0${emailTimer}` : emailTimer}</Text>
                    </View>
                  )}
                  {emailTimer === 0 && (
                    <TouchableOpacity style={styles.receiveCodeButton} onPress={handleReceiveEmailCode}>
                      <Text style={styles.receiveCodeText}>Send Again</Text>
                    </TouchableOpacity>
                  )}
                </View>

                {/* Finish Button */}
                <TouchableOpacity style={styles.finishButton}>
                  <Text style={styles.finishButtonText}>Finish</Text>
                </TouchableOpacity>

              </View>

              {/* Back Button */}
              <TouchableOpacity 
                style={styles.backButton}
                onPress={() => router.back()}
              >
                <Ionicons name="arrow-back" size={14} color="#FFFFFF" />
                <Text style={styles.backButtonText}>Back</Text>
              </TouchableOpacity>
            </View>
          </KeyboardAvoidingView>

          {/* Info Modal Phone */}
          <Modal visible={showPhoneInfo} transparent animationType="fade">
            <View style={styles.modalOverlay}>
              <View style={styles.modalContent}>
                <View style={styles.modalHeader}>
                  <Text style={styles.modalTitle}>Information</Text>
                  <TouchableOpacity onPress={() => setShowPhoneInfo(false)}>
                    <Ionicons name="close-outline" size={26} color="#FF6347" />
                  </TouchableOpacity>
                </View>
                <Text style={styles.modalBody}>
                  The verification code will be sent to the phone number that you registered
                </Text>
              </View>
            </View>
          </Modal>

          {/* Info Modal Email */}
          <Modal visible={showEmailInfo} transparent animationType="fade">
            <View style={styles.modalOverlay}>
              <View style={styles.modalContent}>
                <View style={styles.modalHeader}>
                  <Text style={styles.modalTitle}>Information</Text>
                  <TouchableOpacity onPress={() => setShowEmailInfo(false)}>
                    <Ionicons name="close-outline" size={26} color="#FF6347" />
                  </TouchableOpacity>
                </View>
                <Text style={styles.modalBody}>
                  The verification code will be sent to the Email that you registered
                </Text>
              </View>
            </View>
          </Modal>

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
    color: '#FFFFFF',
    marginBottom: 30,
    textShadowColor: 'rgba(0, 0, 0, 0.5)',
    textShadowOffset: { width: 0, height: 2 },
    textShadowRadius: 4,
  },
  formContainer: {
    width: '100%',
    backgroundColor: 'rgba(0, 0, 0, 0.4)',
    borderRadius: 40,
    paddingVertical: 35,
    paddingHorizontal: 25,
    alignItems: 'center',
    borderWidth: 1,
    borderColor: 'rgba(255, 255, 255, 0.1)',
  },
  sectionContainer: {
    width: '100%',
    marginBottom: 30,
  },
  sectionHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    marginBottom: 15,
  },
  sectionTitle: {
    color: '#FFFFFF',
    fontSize: 18,
    fontWeight: '700',
    marginRight: 8,
  },
  otpRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    width: '100%',
    marginBottom: 10,
    paddingHorizontal: 5,
  },
  otpInputContainer: {
    width: 65,
    height: 65,
    borderRadius: 35, // More circular to adapt to jagged simulation
    backgroundColor: '#8AEDBD', // Teal/Green background based on the design
    justifyContent: 'center',
    alignItems: 'center',
    shadowColor: '#A8F4AC',
    shadowOffset: { width: 0, height: 0 },
    shadowOpacity: 0.8,
    shadowRadius: 10,
    elevation: 8,
    // Add border radiuses to simulate slight jaggedness without assets
    borderTopLeftRadius: 30,
    borderTopRightRadius: 35,
    borderBottomLeftRadius: 35,
    borderBottomRightRadius: 30,
  },
  otpInputError: {
    backgroundColor: '#EF4444', // Red for error
    shadowColor: '#EF4444',
  },
  otpInput: {
    fontSize: 26,
    color: '#222222',
    textAlign: 'center',
    width: '100%',
    height: '100%',
  },
  receiveCodeButton: {
    alignSelf: 'flex-end',
    backgroundColor: '#308B7A', // Adjusted slightly darker for UI
    paddingVertical: 8,
    paddingHorizontal: 20,
    borderRadius: 15,
    minWidth: 110,
    alignItems: 'center',
  },
  receiveCodeText: {
    color: '#000000',
    fontSize: 13,
    fontWeight: '700',
  },
  finishButton: {
    backgroundColor: '#A8F4AC',
    paddingVertical: 14,
    paddingHorizontal: 45,
    borderRadius: 30,
    marginTop: 10,
    shadowColor: '#A8F4AC',
    shadowOffset: { width: 0, height: 0 },
    shadowOpacity: 0.9,
    shadowRadius: 15,
    elevation: 10,
  },
  finishButtonText: {
    color: '#000000',
    fontSize: 16,
    fontWeight: '700',
  },
  backButton: {
    flexDirection: 'row',
    backgroundColor: 'rgba(0, 0, 0, 0.6)',
    paddingVertical: 10,
    paddingHorizontal: 20,
    borderRadius: 20,
    alignItems: 'center',
    marginTop: 40,
    gap: 6,
  },
  backButtonText: {
    color: '#FFFFFF',
    fontSize: 14,
    fontWeight: '600',
  },
  modalOverlay: {
    flex: 1,
    paddingHorizontal: 25,
    backgroundColor: 'rgba(0,0,0,0.6)',
    justifyContent: 'center',
    alignItems: 'center',
  },
  modalContent: {
    backgroundColor: '#262626',
    borderRadius: 20,
    padding: 20,
    borderWidth: 1,
    borderColor: '#444',
    width: '100%',
    shadowColor: '#000',
    shadowOffset: { width: 0, height: 4 },
    shadowOpacity: 0.5,
    shadowRadius: 10,
    elevation: 15,
  },
  modalHeader: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    marginBottom: 20,
  },
  modalTitle: {
    color: '#FFD700', // Yellow
    fontSize: 22,
    fontWeight: '700',
  },
  modalBody: {
    color: '#FFFFFF',
    fontSize: 16,
    textAlign: 'center',
    fontWeight: '500',
    lineHeight: 22,
    marginBottom: 10,
  }
});

