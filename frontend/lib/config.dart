/// App Configuration
/// 
/// ACADEMIC NOTE: Centralized config for easy environment switching.
/// In production, would use flutter_dotenv or build flavors.
class AppConfig {
  // Backend API URL
  // Change this to your backend URL
  static const String baseUrl = 'http://localhost:8000';
  
  // API Endpoints
  static const String apiPrefix = '/api';
  
  // Firebase Config
  static const bool firebaseEnabled = false; // Set to true when Firebase is configured
  
  // Dev Mode
  static const bool allowDevMode = true; // Set to false in production
  
  // App Info
  static const String appName = 'TravelLanka';
  static const String appVersion = '1.0.0';
  
  // API Timeouts
  static const Duration requestTimeout = Duration(seconds: 30);
  static const Duration connectionTimeout = Duration(seconds: 15);
}
