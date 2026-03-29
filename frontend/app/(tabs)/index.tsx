import { StyleSheet, Text, View, TouchableOpacity, SafeAreaView, StatusBar, Image } from 'react-native';
import { useRouter } from 'expo-router';
import { useFonts } from 'expo-font';

export default function HomeScreen() {
  const router = useRouter();

  return (
    <SafeAreaView style={styles.container}>
      <StatusBar barStyle="light-content" />

      {/* BACKGROUND: Solid Blue matching the Figma */}
      <View style={styles.background}>

        {/* LOGO SECTION */}
        <View style={styles.logoContainer}>
          <Image
            source={require('../../assets/images/logo.png')}
            style={styles.logoImage}
            resizeMode="contain"
          />

          <View style={styles.taglineContainer}>
            <Text style={styles.taglineText}>Travel Like Never Before</Text>
            {/* The little underline you have under "Like" in the image */}
          </View>
        </View>

        {/* BUTTONS SECTION */}
        <View style={styles.buttonContainer}>

          {/* SIGN IN BUTTON: Light Green with Glow */}
          <TouchableOpacity
            style={[styles.button, styles.signInButton]}
            onPress={() => router.push('/signin')}
          >
            <Text style={styles.buttonText}>Sign In</Text>
          </TouchableOpacity>

          {/* SIGN UP BUTTON: Cyan with Glow */}
          <TouchableOpacity
            style={[styles.button, styles.signUpButton]}
            onPress={() => router.push('/signup')}
          >
            <Text style={styles.buttonText}>Sign Up</Text>
          </TouchableOpacity>

        </View>
      </View>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: '#3b82f6', // Bright sky blue matching the screenshot
  },
  loadingContainer: {
    flex: 1,
    backgroundColor: '#3b82f6',
  },
  background: {
    flex: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  logoContainer: {
    alignItems: 'center',
    marginBottom: 80,
  },
  logoImage: {
    width: 280,
    height: 180,
    marginBottom: 2,
  },
  taglineContainer: {
    alignItems: 'center',
    marginTop: -10,
  },
  taglineText: {
    fontFamily: 'RemachineScript',
    fontSize: 30, // Increased slightly as custom script fonts often render smaller
    color: '#FFFFFF',
  },
  buttonContainer: {
    width: '100%',
    alignItems: 'center',
  },
  button: {
    width: '65%',
    paddingVertical: 18,
    borderRadius: 30,
    alignItems: 'center',
    justifyContent: 'center',
    marginBottom: 25,
    // Add glowing drop shadow that matches the Figma
    shadowOffset: { width: 0, height: 4 },
    shadowOpacity: 0.9,
    shadowRadius: 15,
    elevation: 10,
  },
  signInButton: {
    backgroundColor: '#A8F4AC', // Custom light green
    shadowColor: '#A8F4AC',    // Green glowing shadow
  },
  signUpButton: {
    backgroundColor: '#1FD4C5', // Custom turquoise/cyan
    shadowColor: '#1FD4C5',    // Cyan glowing shadow
  },
  buttonText: {
    color: '#000000',
    fontSize: 16,
    fontWeight: '700',
  },
});
