import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/locale_service.dart';
import '../main.dart' show themeNotifier, saveThemePref;
import 'landing_page.dart';
import 'travel_preferences_screen.dart';
import 'active_trip_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isLoading = true;
  String? _error;

  String _email = '';
  String _fullName = '';
  bool _isOAuthUser = false;
  int _savedTripCount = 0;
  bool _hasActiveTrip = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final token = await AuthService.getToken();
      if (token == null) {
        _forceLogout();
        return;
      }
      final results = await Future.wait([
        ApiService.getMe(token),
        ApiService.getSavedItineraries(token: token),
        ApiService.getActiveTrip(token: token),
      ]);
      final user = results[0] as Map<String, dynamic>;
      final saved = results[1] as List;
      final activeTrip = results[2] as Map<String, dynamic>?;
      if (mounted) {
        setState(() {
          _email = user['email'] as String? ?? '';
          _fullName = user['full_name'] as String? ?? '';
          _isOAuthUser = (user['oauth_provider'] as String?) != null;
          _savedTripCount = saved.length;
          _hasActiveTrip = activeTrip?['itinerary'] != null;
          _isLoading = false;
        });
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await AuthService.logout();
        _forceLogout();
        return;
      }
      if (mounted) setState(() { _error = e.message; _isLoading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _isLoading = false; });
    }
  }

  void _forceLogout() {
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LandingPage()),
      (_) => false,
    );
  }

  // ── Edit name dialog ──────────────────────────────────────────────────────

  Future<void> _editName() async {
    final loc = AppLocalizations.of(context);
    final ctrl = TextEditingController(text: _fullName);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _InputDialog(
        title: loc.displayName,
        controller: ctrl,
        hint: loc.displayName,
        actionLabel: loc.save,
      ),
    );
    if (confirmed != true || !mounted) return;
    final newName = ctrl.text.trim();
    if (newName.isEmpty || newName == _fullName) return;
    await _patchMe({'full_name': newName}, onSuccess: () {
      setState(() => _fullName = newName);
      AuthService.saveUserInfo(email: _email, name: newName);
    });
  }

  // ── Change password dialog ────────────────────────────────────────────────

  Future<void> _changePassword() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordDialog(
        currentCtrl: currentCtrl,
        newCtrl: newCtrl,
      ),
    );
    if (confirmed != true || !mounted) return;
    await _patchMe({
      'current_password': currentCtrl.text,
      'new_password': newCtrl.text,
    }, onSuccess: () => _showSnack('Password updated.', success: true));
  }

  Future<void> _patchMe(
    Map<String, dynamic> body, {
    required VoidCallback onSuccess,
  }) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) { _forceLogout(); return; }
      await ApiService.updateMe(body, token: token);
      if (mounted) onSuccess();
    } on ApiException catch (e) {
      if (e.statusCode == 401) { await AuthService.logout(); _forceLogout(); return; }
      if (mounted) _showSnack(e.message, success: false);
    } catch (_) {
      if (mounted) _showSnack('Update failed. Check your connection.', success: false);
    }
  }

  // ── Delete account ────────────────────────────────────────────────────────

  Future<void> _deleteAccount() async {
    final loc = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A2035),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(loc.deleteAccountTitle,
            style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 16)),
        content: Text(
          loc.deleteAccountConfirm,
          style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(loc.cancel, style: const TextStyle(color: Color(0xFF888888))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(loc.delete, style: const TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final token = await AuthService.getToken();
      if (token == null) throw Exception('Not logged in');
      await ApiService.deleteMe(token: token);
      await AuthService.logout();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LandingPage()),
          (_) => false,
        );
      }
    } on ApiException catch (e) {
      if (mounted) _showSnack(e.message, success: false);
    } catch (_) {
      if (mounted) _showSnack('Delete failed. Check your connection.', success: false);
    }
  }

  // ── Logout ────────────────────────────────────────────────────────────────

  Future<void> _logout() async {
    await AuthService.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LandingPage()),
      (_) => false,
    );
  }

  void _showSnack(String msg, {required bool success}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: success ? const Color(0xFF40C9A2) : Colors.redAccent,
      behavior: SnackBarBehavior.floating,
    ));
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF141115),
      appBar: _buildAppBar(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF33A1FD)))
          : _error != null
              ? _buildError()
              : _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final loc = AppLocalizations.of(context);
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A2340), Color(0xFF141115)],
          ),
        ),
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF33A1FD), size: 18),
        onPressed: () => Navigator.pop(context),
      ),
      title: Text(
        loc.profile,
        style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 16, fontWeight: FontWeight.w700),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, color: Color(0xFF555555), size: 48),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 13)),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: _load,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF2176FF).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.5)),
                ),
                child: const Text('Retry', style: TextStyle(color: Color(0xFF33A1FD), fontSize: 13)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    final loc = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAvatar(),
          const SizedBox(height: 32),
          _sectionLabel(loc.account),
          const SizedBox(height: 10),
          _buildInfoTile(
            icon: Icons.person_outline,
            label: loc.displayName,
            value: _fullName.isEmpty ? loc.notSet : _fullName,
            onTap: _editName,
            trailingIcon: Icons.edit_outlined,
          ),
          _buildInfoTile(
            icon: Icons.email_outlined,
            label: loc.emailLabel,
            value: _email,
          ),
          if (!_isOAuthUser) ...[
            const SizedBox(height: 8),
            _buildInfoTile(
              icon: Icons.lock_outline,
              label: loc.passwordLabel,
              value: '••••••••',
              onTap: _changePassword,
              trailingIcon: Icons.chevron_right,
            ),
          ],
          if (_isOAuthUser)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _buildInfoTile(
                icon: Icons.account_circle_outlined,
                label: loc.signInMethod,
                value: 'Google',
              ),
            ),
          const SizedBox(height: 24),
          _sectionLabel(loc.appearance),
          const SizedBox(height: 10),
          _buildAppearanceToggle(),
          const SizedBox(height: 12),
          _buildLanguagePicker(),
          const SizedBox(height: 12),
          _buildTravelPreferencesTile(),
          const SizedBox(height: 8),
          _buildOngoingTripTile(),
          const SizedBox(height: 24),
          _sectionLabel(loc.stats),
          const SizedBox(height: 10),
          _buildStatCard(),
          const SizedBox(height: 32),
          _buildSignOutButton(),
          const SizedBox(height: 16),
          _buildDangerZone(),
        ],
      ),
    );
  }

  // ── Language picker ───────────────────────────────────────────────────────

  Widget _buildLanguagePicker() {
    final loc = AppLocalizations.of(context);
    final code = LocaleService.instance.locale.languageCode;
    final name = code == 'si' ? loc.langSi : code == 'ta' ? loc.langTa : loc.langEn;
    return GestureDetector(
      onTap: _showLanguagePicker,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF1C2340),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            const Icon(Icons.language, color: Color(0xFF33A1FD), size: 18),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(loc.appLanguage,
                      style: const TextStyle(
                          color: Color(0xFF888888), fontSize: 11)),
                  const SizedBox(height: 2),
                  Text(name,
                      style: const TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 14,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right,
                color: Color(0xFF444444), size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildTravelPreferencesTile() {
    final loc = AppLocalizations.of(context);
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const TravelPreferencesScreen()),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF1C2340),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            const Icon(Icons.tune, color: Color(0xFF33A1FD), size: 18),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(loc.travelPreferences,
                      style: const TextStyle(
                          color: Color(0xFF888888), fontSize: 11)),
                  const SizedBox(height: 2),
                  Text(loc.travelPreferences,
                      style: const TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 14,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right,
                color: Color(0xFF444444), size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildOngoingTripTile() {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ActiveTripScreen()),
      ).then((_) => _load()),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF1C2340),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hasActiveTrip
                ? const Color(0xFF40C9A2).withValues(alpha: 0.45)
                : const Color(0xFF2176FF).withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.flight_takeoff_rounded,
              color: _hasActiveTrip ? const Color(0xFF40C9A2) : const Color(0xFF33A1FD),
              size: 18,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Trip',
                      style: TextStyle(color: Color(0xFF888888), fontSize: 11)),
                  const SizedBox(height: 2),
                  const Text('Ongoing Trip',
                      style: TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 14,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            if (_hasActiveTrip)
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF40C9A2).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.55)),
                ),
                child: const Text('ACTIVE',
                    style: TextStyle(
                        color: Color(0xFF40C9A2), fontSize: 9, fontWeight: FontWeight.w800)),
              ),
            const Icon(Icons.chevron_right, color: Color(0xFF444444), size: 18),
          ],
        ),
      ),
    );
  }

  void _showLanguagePicker() {
    final loc = AppLocalizations.of(context);
    final langs = [
      ('en', '🇬🇧', loc.langEn),
      ('si', '🇱🇰', loc.langSi),
      ('ta', '🇮🇳', loc.langTa),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A2035),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(loc.appLanguage,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              ...langs.map((l) => _langOption(l.$1, l.$2, l.$3)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _langOption(String code, String flag, String name) {
    final selected =
        LocaleService.instance.locale.languageCode == code;
    return GestureDetector(
      onTap: () {
        LocaleService.instance.setLocale(Locale(code));
        Navigator.pop(context);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF2176FF).withValues(alpha: 0.15)
              : const Color(0xFF0E1320),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? const Color(0xFF2176FF).withValues(alpha: 0.60)
                : Colors.white.withValues(alpha: 0.07),
          ),
        ),
        child: Row(
          children: [
            Text(flag, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(name,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500)),
            ),
            if (selected)
              const Icon(Icons.check_circle,
                  color: Color(0xFF33A1FD), size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    final initials = _fullName.trim().isNotEmpty
        ? _fullName.trim().split(' ').map((w) => w[0]).take(2).join().toUpperCase()
        : (_email.isNotEmpty ? _email[0].toUpperCase() : '?');

    return Center(
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF2176FF), Color(0xFF40C9A2)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2176FF).withValues(alpha: 0.4),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Center(
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _fullName.isEmpty ? 'Traveller' : _fullName,
            style: const TextStyle(
              color: Color(0xFFFDFFFC),
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _email,
            style: const TextStyle(color: Color(0xFF888888), fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Text(
      label.toUpperCase(),
      style: const TextStyle(
        color: Color(0xFF888888),
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onTap,
    IconData? trailingIcon,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF1C2340),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF33A1FD), size: 18),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(color: Color(0xFF888888), fontSize: 11)),
                  const SizedBox(height: 2),
                  Text(value,
                      style: const TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 14,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            if (trailingIcon != null)
              Icon(trailingIcon, color: const Color(0xFF444444), size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard() {
    final loc = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C2340),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF40C9A2).withValues(alpha: 0.12),
            ),
            child: const Icon(Icons.bookmark_outlined, color: Color(0xFF40C9A2), size: 22),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$_savedTripCount',
                style: const TextStyle(
                  color: Color(0xFF40C9A2),
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                loc.savedTripsLabel,
                style: const TextStyle(color: Color(0xFF888888), fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAppearanceToggle() {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, _) {
        final loc = AppLocalizations.of(context);
        final isDark = mode == ThemeMode.dark;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF1C2340),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Icon(
                isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                color: const Color(0xFF33A1FD),
                size: 18,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(loc.theme,
                        style: const TextStyle(color: Color(0xFF888888), fontSize: 11)),
                    const SizedBox(height: 2),
                    Text(
                      isDark ? loc.darkMode : loc.lightMode,
                      style: const TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              Switch(
                value: isDark,
                onChanged: (val) {
                  themeNotifier.value = val ? ThemeMode.dark : ThemeMode.light;
                  saveThemePref(val);
                },
                activeThumbColor: const Color(0xFF33A1FD),
                inactiveThumbColor: const Color(0xFF888888),
                inactiveTrackColor: const Color(0xFF333333),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSignOutButton() {
    final loc = AppLocalizations.of(context);
    return GestureDetector(
      onTap: _logout,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF2176FF).withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.logout, color: Color(0xFF33A1FD), size: 18),
            const SizedBox(width: 8),
            Text(
              loc.signOut,
              style: const TextStyle(
                  color: Color(0xFF33A1FD), fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDangerZone() {
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(loc.dangerZone),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _deleteAccount,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: Colors.redAccent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.delete_forever_outlined, color: Colors.redAccent, size: 18),
                const SizedBox(width: 8),
                Text(
                  loc.deleteAccount,
                  style: const TextStyle(
                      color: Colors.redAccent, fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Dialogs ───────────────────────────────────────────────────────────────────

class _InputDialog extends StatelessWidget {
  final String title;
  final TextEditingController controller;
  final String hint;
  final String actionLabel;

  const _InputDialog({
    required this.title,
    required this.controller,
    required this.hint,
    required this.actionLabel,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A2035),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(title,
          style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 16)),
      content: TextField(
        controller: controller,
        autofocus: true,
        style: const TextStyle(color: Color(0xFFFDFFFC)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFF666666)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: const Color(0xFF2176FF).withValues(alpha: 0.4)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFF33A1FD)),
          ),
          filled: true,
          fillColor: const Color(0xFF0E1320),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(AppLocalizations.of(context).cancel,
              style: const TextStyle(color: Color(0xFF888888))),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(actionLabel,
              style: const TextStyle(color: Color(0xFF33A1FD), fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  final TextEditingController currentCtrl;
  final TextEditingController newCtrl;
  const _PasswordDialog({required this.currentCtrl, required this.newCtrl});

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  bool _showCurrent = false;
  bool _showNew = false;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor: const Color(0xFF1A2035),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('${loc.passwordLabel} →',
          style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 16)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field(
            ctrl: widget.currentCtrl,
            hint: loc.passwordLabel,
            obscure: !_showCurrent,
            toggle: () => setState(() => _showCurrent = !_showCurrent),
          ),
          const SizedBox(height: 12),
          _field(
            ctrl: widget.newCtrl,
            hint: '${loc.passwordLabel} (min 8)',
            obscure: !_showNew,
            toggle: () => setState(() => _showNew = !_showNew),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(loc.cancel, style: const TextStyle(color: Color(0xFF888888))),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(loc.update,
              style: const TextStyle(color: Color(0xFF33A1FD), fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _field({
    required TextEditingController ctrl,
    required String hint,
    required bool obscure,
    required VoidCallback toggle,
  }) {
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF666666), fontSize: 13),
        suffixIcon: IconButton(
          icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              color: const Color(0xFF888888), size: 18),
          onPressed: toggle,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: const Color(0xFF2176FF).withValues(alpha: 0.4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF33A1FD)),
        ),
        filled: true,
        fillColor: const Color(0xFF0E1320),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}
