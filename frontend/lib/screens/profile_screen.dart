import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _profile;
  bool _isLoading = true;
  bool _isEditing = false;
  String? _errorMessage;

  final _formKey = GlobalKey<FormState>();
  late TextEditingController _countryController;
  late TextEditingController _defaultBudgetController;
  String? _travelStyle;
  String? _transportPreference;

  @override
  void initState() {
    super.initState();
    _countryController = TextEditingController();
    _defaultBudgetController = TextEditingController();
    _loadProfile();
  }

  @override
  void dispose() {
    _countryController.dispose();
    _defaultBudgetController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final apiService = context.read<ApiService>();
      final profile = await apiService.getUserProfile();

      setState(() {
        _profile = profile;
        _countryController.text = profile['country'] ?? '';
        _defaultBudgetController.text =
            profile['default_budget']?.toString() ?? '';
        _travelStyle = profile['travel_style'];
        _transportPreference = profile['transport_preference'];
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final apiService = context.read<ApiService>();
      final data = {
        if (_countryController.text.isNotEmpty)
          'country': _countryController.text,
        if (_defaultBudgetController.text.isNotEmpty)
          'default_budget': int.tryParse(_defaultBudgetController.text),
        if (_travelStyle != null) 'travel_style': _travelStyle,
        if (_transportPreference != null)
          'transport_preference': _transportPreference,
      };

      final updated = await apiService.updateUserProfile(data);

      setState(() {
        _profile = updated;
        _isEditing = false;
        _isLoading = false;
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _logout() async {
    final authService = context.read<AuthService>();
    await authService.logout();

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          if (!_isEditing && !_isLoading)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () {
                setState(() {
                  _isEditing = true;
                });
              },
            ),
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                setState(() {
                  _isEditing = false;
                });
                _loadProfile();
              },
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline,
                          size: 64, color: Colors.red[300]),
                      const SizedBox(height: 16),
                      Text('Error: $_errorMessage'),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadProfile,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // User Info Card
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                CircleAvatar(
                                  radius: 40,
                                  backgroundColor:
                                      Theme.of(context).colorScheme.primary,
                                  child: const Icon(Icons.person,
                                      size: 40, color: Colors.white),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _profile?['email'] ?? 'User',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 8),
                                if (authService.isDevMode)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.amber[100],
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.developer_mode,
                                            size: 16, color: Colors.amber[900]),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Dev Mode: ${authService.devUid}',
                                          style: TextStyle(
                                            color: Colors.amber[900],
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Country
                        TextFormField(
                          controller: _countryController,
                          decoration: const InputDecoration(
                            labelText: 'Country',
                            prefixIcon: Icon(Icons.flag),
                          ),
                          enabled: _isEditing,
                        ),
                        const SizedBox(height: 16),

                        // Default Budget
                        TextFormField(
                          controller: _defaultBudgetController,
                          decoration: const InputDecoration(
                            labelText: 'Default Budget (LKR)',
                            prefixIcon: Icon(Icons.attach_money),
                          ),
                          keyboardType: TextInputType.number,
                          enabled: _isEditing,
                          validator: (value) {
                            if (value != null && value.isNotEmpty) {
                              if (int.tryParse(value) == null) {
                                return 'Please enter a valid number';
                              }
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Travel Style
                        DropdownButtonFormField<String>(
                          initialValue: _travelStyle,
                          decoration: const InputDecoration(
                            labelText: 'Travel Style',
                            prefixIcon: Icon(Icons.style),
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: 'relaxed', child: Text('Relaxed')),
                            DropdownMenuItem(
                                value: 'moderate', child: Text('Moderate')),
                            DropdownMenuItem(
                                value: 'adventurous',
                                child: Text('Adventurous')),
                          ],
                          onChanged: _isEditing
                              ? (value) {
                                  setState(() {
                                    _travelStyle = value;
                                  });
                                }
                              : null,
                        ),
                        const SizedBox(height: 16),

                        // Transport Preference
                        DropdownButtonFormField<String>(
                          initialValue: _transportPreference,
                          decoration: const InputDecoration(
                            labelText: 'Transport Preference',
                            prefixIcon: Icon(Icons.directions_bus),
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: 'public',
                                child: Text('Public Transport')),
                            DropdownMenuItem(
                                value: 'private', child: Text('Private Car')),
                            DropdownMenuItem(
                                value: 'mixed', child: Text('Mixed')),
                          ],
                          onChanged: _isEditing
                              ? (value) {
                                  setState(() {
                                    _transportPreference = value;
                                  });
                                }
                              : null,
                        ),
                        const SizedBox(height: 24),

                        // Save Button (when editing)
                        if (_isEditing)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _updateProfile,
                              child: const Text('Save Changes'),
                            ),
                          ),

                        const SizedBox(height: 16),

                        // Logout Button
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _logout,
                            icon: const Icon(Icons.logout),
                            label: const Text('Logout'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
