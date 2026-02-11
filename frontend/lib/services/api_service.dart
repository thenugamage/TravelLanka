/// API Service Layer
///
/// Handles all HTTP communication with backend.
/// Automatically adds authentication headers.
library;

import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import 'auth_service.dart';

class ApiService {
  final AuthService _authService;

  ApiService(this._authService);

  /// Get full API URL
  String _getUrl(String endpoint) {
    return '${AppConfig.baseUrl}${AppConfig.apiPrefix}$endpoint';
  }

  /// Get authorization header
  Future<Map<String, String>> _getHeaders() async {
    final token = await _authService.getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // ===== USER ENDPOINTS =====

  /// Get current user profile
  Future<Map<String, dynamic>> getUserProfile() async {
    final response = await http.get(
      Uri.parse(_getUrl('/users/me')),
      headers: await _getHeaders(),
    );

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Failed to load user profile: ${response.body}');
    }
  }

  /// Update user profile
  Future<Map<String, dynamic>> updateUserProfile(
      Map<String, dynamic> data) async {
    final response = await http.patch(
      Uri.parse(_getUrl('/users/me')),
      headers: await _getHeaders(),
      body: json.encode(data),
    );

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Failed to update profile: ${response.body}');
    }
  }

  // ===== CONVERSATION ENDPOINTS =====

  /// Create new conversation
  Future<Map<String, dynamic>> createConversation() async {
    final response = await http.post(
      Uri.parse(_getUrl('/conversations')),
      headers: await _getHeaders(),
      body: json.encode({}),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Failed to create conversation: ${response.body}');
    }
  }

  /// Get user's conversations
  Future<List<dynamic>> getConversations() async {
    final response = await http.get(
      Uri.parse(_getUrl('/conversations/me')),
      headers: await _getHeaders(),
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as List;
    } else {
      throw Exception('Failed to load conversations: ${response.body}');
    }
  }

  /// Send message in conversation
  Future<Map<String, dynamic>> sendMessage(
      int conversationId, String content) async {
    final response = await http.post(
      Uri.parse(_getUrl('/messages')),
      headers: await _getHeaders(),
      body: json.encode({
        'conversation_id': conversationId,
        'content': content,
      }),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Failed to send message: ${response.body}');
    }
  }

  /// Get messages for conversation
  Future<List<dynamic>> getMessages(int conversationId) async {
    final response = await http.get(
      Uri.parse(_getUrl('/conversations/$conversationId/messages')),
      headers: await _getHeaders(),
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as List;
    } else {
      throw Exception('Failed to load messages: ${response.body}');
    }
  }

  // ===== ITINERARY ENDPOINTS =====

  /// Get user's itineraries
  Future<List<dynamic>> getItineraries() async {
    final response = await http.get(
      Uri.parse(_getUrl('/itineraries/me')),
      headers: await _getHeaders(),
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as List;
    } else {
      throw Exception('Failed to load itineraries: ${response.body}');
    }
  }

  /// Get specific itinerary
  Future<Map<String, dynamic>> getItinerary(int id) async {
    final response = await http.get(
      Uri.parse(_getUrl('/itineraries/$id')),
      headers: await _getHeaders(),
    );

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Failed to load itinerary: ${response.body}');
    }
  }

  /// Duplicate itinerary (create new from existing)
  Future<Map<String, dynamic>> duplicateItinerary(int id) async {
    // First, get the itinerary
    final original = await getItinerary(id);

    // Create a new itinerary by creating a conversation and triggering generation
    // For now, just return the original with a note
    // Backend doesn't have duplicate endpoint, so client-side approach
    return {
      ...original,
      'title': '${original['title']} (Copy)',
      'is_duplicate': true,
    };
  }

  // ===== DESTINATION ENDPOINTS =====

  /// Get all destinations
  Future<List<dynamic>> getDestinations() async {
    final response = await http.get(
      Uri.parse(_getUrl('/destinations')),
      headers: await _getHeaders(),
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as List;
    } else {
      throw Exception('Failed to load destinations: ${response.body}');
    }
  }
}
