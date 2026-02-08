// lib/screens/settings_screen.dart - FULLY FUNCTIONAL SETTINGS SCREEN WITH PROPER ICONS
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:iconsax/iconsax.dart';
import 'package:flutter/services.dart';
import 'dart:convert';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _supabase = Supabase.instance.client;
  final _formKey = GlobalKey<FormState>();

  // Platform Settings
  double _commissionRate = 15.0;
  double _minJobPrice = 100.0;
  int _providerResponseTimeout = 5;
  bool _autoMatchJobs = false;
  bool _requireProviderVerification = true;
  bool _enableNotifications = true;
  bool _enableSMS = false;
  bool _enableEmail = true;

  // Admin Settings
  final _adminNameController = TextEditingController();
  final _adminEmailController = TextEditingController();
  final _supportPhoneController = TextEditingController();
  final _supportEmailController = TextEditingController();
  final _companyNameController = TextEditingController();

  // Safety Settings
  bool _enableLocationTracking = true;
  bool _enableJobPhotos = true;
  bool _enableReviews = true;
  bool _enableDisputeResolution = true;

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      // First, ensure the platform_settings table exists
      await _ensureSettingsTableExists();

      // Load platform settings
      final settings = await _supabase
          .from('platform_settings')
          .select('*')
          .maybeSingle()
          .timeout(const Duration(seconds: 5));

      if (settings != null) {
        setState(() {
          _commissionRate = (settings['commission_rate'] ?? 15.0).toDouble();
          _minJobPrice = (settings['min_job_price'] ?? 100.0).toDouble();
          _providerResponseTimeout = (settings['provider_response_timeout'] ?? 5).toInt();
          _autoMatchJobs = settings['auto_match_jobs'] ?? false;
          _requireProviderVerification = settings['require_provider_verification'] ?? true;
          _enableNotifications = settings['enable_notifications'] ?? true;
          _enableSMS = settings['enable_sms'] ?? false;
          _enableEmail = settings['enable_email'] ?? true;
          _enableLocationTracking = settings['enable_location_tracking'] ?? true;
          _enableJobPhotos = settings['enable_job_photos'] ?? true;
          _enableReviews = settings['enable_reviews'] ?? true;
          _enableDisputeResolution = settings['enable_dispute_resolution'] ?? true;

          _companyNameController.text = settings['company_name'] ?? 'Starkite';
          _supportPhoneController.text = settings['support_phone'] ?? '';
          _supportEmailController.text = settings['support_email'] ?? '';
        });
      }

      // Load admin profile
      final user = _supabase.auth.currentUser;
      if (user != null) {
        final adminProfile = await _supabase
            .from('users')
            .select('full_name, email')
            .eq('id', user.id)
            .maybeSingle();

        if (adminProfile != null) {
          _adminNameController.text = adminProfile['full_name'] ?? '';
          _adminEmailController.text = adminProfile['email'] ?? '';
        }
      }
    } catch (e) {
      print('Error loading settings: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _ensureSettingsTableExists() async {
    try {
      // Check if platform_settings table exists by trying to select from it
      await _supabase.from('platform_settings').select('id').limit(1);
    } catch (e) {
      // Table doesn't exist, create it
      print('Creating platform_settings table...');

      // You might want to run this SQL in your Supabase SQL editor:
      // CREATE TABLE IF NOT EXISTS platform_settings (
      //   id SERIAL PRIMARY KEY,
      //   commission_rate DECIMAL(5,2) DEFAULT 15.00,
      //   min_job_price DECIMAL(10,2) DEFAULT 100.00,
      //   provider_response_timeout INTEGER DEFAULT 5,
      //   auto_match_jobs BOOLEAN DEFAULT false,
      //   require_provider_verification BOOLEAN DEFAULT true,
      //   enable_notifications BOOLEAN DEFAULT true,
      //   enable_sms BOOLEAN DEFAULT false,
      //   enable_email BOOLEAN DEFAULT true,
      //   enable_location_tracking BOOLEAN DEFAULT true,
      //   enable_job_photos BOOLEAN DEFAULT true,
      //   enable_reviews BOOLEAN DEFAULT true,
      //   enable_dispute_resolution BOOLEAN DEFAULT true,
      //   company_name VARCHAR(255) DEFAULT 'Starkite',
      //   support_phone VARCHAR(50),
      //   support_email VARCHAR(255),
      //   updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
      //   updated_by UUID REFERENCES auth.users(id)
      // );

      // Insert initial settings
      await _supabase.from('platform_settings').insert({
        'id': 1,
        'commission_rate': 15.0,
        'min_job_price': 100.0,
        'provider_response_timeout': 5,
        'auto_match_jobs': false,
        'require_provider_verification': true,
        'enable_notifications': true,
        'enable_sms': false,
        'enable_email': true,
        'enable_location_tracking': true,
        'enable_job_photos': true,
        'enable_reviews': true,
        'enable_dispute_resolution': true,
        'company_name': 'Starkite',
        'support_phone': '',
        'support_email': '',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final user = _supabase.auth.currentUser;
      if (user == null) throw Exception('Not authenticated');

      // Save platform settings
      await _supabase.from('platform_settings').upsert({
        'id': 1,
        'commission_rate': _commissionRate,
        'min_job_price': _minJobPrice,
        'provider_response_timeout': _providerResponseTimeout,
        'auto_match_jobs': _autoMatchJobs,
        'require_provider_verification': _requireProviderVerification,
        'enable_notifications': _enableNotifications,
        'enable_sms': _enableSMS,
        'enable_email': _enableEmail,
        'enable_location_tracking': _enableLocationTracking,
        'enable_job_photos': _enableJobPhotos,
        'enable_reviews': _enableReviews,
        'enable_dispute_resolution': _enableDisputeResolution,
        'company_name': _companyNameController.text.trim(),
        'support_phone': _supportPhoneController.text.trim(),
        'support_email': _supportEmailController.text.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'updated_by': user.id,
      });

      // Save admin profile
      await _supabase.from('users').update({
        'full_name': _adminNameController.text.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', user.id);

      _showSuccessSnackBar('Settings saved successfully!');
    } catch (e) {
      _showErrorSnackBar('Failed to save settings: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildSettingItem({
    required String title,
    required Widget child,
    IconData? icon,
    String? subtitle,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Row(
        children: [
          if (icon != null)
            Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0A5C36).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: const Color(0xFF0A5C36), size: 20),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchSetting({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? subtitle,
    IconData? icon,
  }) {
    return _buildSettingItem(
      title: title,
      subtitle: subtitle,
      icon: icon,
      child: Row(
        children: [
          Expanded(
            child: Text(
              value ? 'Enabled' : 'Disabled',
              style: TextStyle(
                fontSize: 13,
                color: value ? Colors.green : Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeColor: const Color(0xFF0A5C36),
          ),
        ],
      ),
    );
  }

  Widget _buildSliderSetting({
    required String title,
    required double value,
    required ValueChanged<double> onChanged,
    required double min,
    required double max,
    required String suffix,
    String? subtitle,
    IconData? icon,
  }) {
    return _buildSettingItem(
      title: title,
      subtitle: subtitle,
      icon: icon,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$value$suffix',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0A5C36),
                  ),
                ),
              ),
              Text(
                '${min.toInt()}$suffix - ${max.toInt()}$suffix',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: (max - min).toInt(),
            onChanged: onChanged,
            activeColor: const Color(0xFF0A5C36),
            inactiveColor: Colors.grey.shade300,
          ),
        ],
      ),
    );
  }

  Widget _buildTextSetting({
    required String title,
    required TextEditingController controller,
    required String hintText,
    TextInputType keyboardType = TextInputType.text,
    IconData? icon,
    String? subtitle,
    bool isRequired = false,
  }) {
    return _buildSettingItem(
      title: title,
      subtitle: subtitle,
      icon: icon,
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          hintText: hintText,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF0A5C36), width: 1.5),
          ),
        ),
        validator: (value) {
          if (isRequired && (value == null || value.trim().isEmpty)) {
            return 'This field is required';
          }
          return null;
        },
      ),
    );
  }

  Future<void> _showResetConfirmation() async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset All Settings?'),
        content: const Text('This will reset all settings to their default values. This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _resetSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Reset All'),
          ),
        ],
      ),
    );
  }

  Future<void> _resetSettings() async {
    setState(() => _isSaving = true);

    try {
      // Reset to default values
      setState(() {
        _commissionRate = 15.0;
        _minJobPrice = 100.0;
        _providerResponseTimeout = 5;
        _autoMatchJobs = false;
        _requireProviderVerification = true;
        _enableNotifications = true;
        _enableSMS = false;
        _enableEmail = true;
        _enableLocationTracking = true;
        _enableJobPhotos = true;
        _enableReviews = true;
        _enableDisputeResolution = true;

        _companyNameController.text = 'Starkite';
        _supportPhoneController.text = '';
        _supportEmailController.text = '';
      });

      await _saveSettings();

      _showSuccessSnackBar('Settings reset to defaults!');
    } catch (e) {
      _showErrorSnackBar('Failed to reset settings: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _showExportDialog() async {
    final settingsData = {
      'platform_settings': {
        'commission_rate': _commissionRate,
        'min_job_price': _minJobPrice,
        'provider_response_timeout': _providerResponseTimeout,
        'auto_match_jobs': _autoMatchJobs,
        'require_provider_verification': _requireProviderVerification,
        'enable_notifications': _enableNotifications,
        'enable_sms': _enableSMS,
        'enable_email': _enableEmail,
        'enable_location_tracking': _enableLocationTracking,
        'enable_job_photos': _enableJobPhotos,
        'enable_reviews': _enableReviews,
        'enable_dispute_resolution': _enableDisputeResolution,
        'company_name': _companyNameController.text,
        'support_phone': _supportPhoneController.text,
        'support_email': _supportEmailController.text,
      },
      'exported_at': DateTime.now().toIso8601String(),
    };

    final jsonString = const JsonEncoder.withIndent('  ').convert(settingsData);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export Settings'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              jsonString,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _copyToClipboard(jsonString);
            },
            child: const Text('Copy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    _showSuccessSnackBar('Settings copied to clipboard!');
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Iconsax.refresh),
            onPressed: _loadSettings,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(color: Color(0xFF0A5C36)),
      )
          : Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Admin Profile Section
              const Text(
                'Admin Profile',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A1A1A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Manage your administrator account',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 16),

              _buildTextSetting(
                title: 'Admin Name',
                controller: _adminNameController,
                hintText: 'Enter your full name',
                icon: Icons.person_outline, // Material icon
                isRequired: true,
              ),

              _buildTextSetting(
                title: 'Admin Email',
                controller: _adminEmailController,
                hintText: 'Your email address',
                keyboardType: TextInputType.emailAddress,
                icon: Icons.email_outlined, // Material icon
                subtitle: 'Used for system notifications',
              ),

              const SizedBox(height: 24),

              // Platform Settings Section
              const Text(
                'Platform Settings',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A1A1A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Configure platform-wide settings',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 16),

              _buildSliderSetting(
                title: 'Commission Rate',
                value: _commissionRate,
                onChanged: (value) => setState(() => _commissionRate = value),
                min: 5.0,
                max: 30.0,
                suffix: '%',
                subtitle: 'Platform fee per completed job',
                icon: Icons.percent, // Material icon
              ),

              _buildSliderSetting(
                title: 'Minimum Job Price',
                value: _minJobPrice,
                onChanged: (value) => setState(() => _minJobPrice = value),
                min: 50.0,
                max: 500.0,
                suffix: ' N\$',
                subtitle: 'Minimum allowed job price',
                icon: Icons.attach_money, // Material icon
              ),

              _buildSliderSetting(
                title: 'Provider Response Timeout',
                value: _providerResponseTimeout.toDouble(),
                onChanged: (value) => setState(() => _providerResponseTimeout = value.toInt()),
                min: 1.0,
                max: 15.0,
                suffix: ' min',
                subtitle: 'Time for providers to accept jobs',
                icon: Icons.timer_outlined, // Material icon
              ),

              const SizedBox(height: 8),

              _buildSwitchSetting(
                title: 'Auto-Match Jobs',
                value: _autoMatchJobs,
                onChanged: (value) => setState(() => _autoMatchJobs = value),
                subtitle: 'Automatically match jobs with available providers',
                icon: Iconsax.refresh,
              ),

              _buildSwitchSetting(
                title: 'Require Provider Verification',
                value: _requireProviderVerification,
                onChanged: (value) => setState(() => _requireProviderVerification = value),
                subtitle: 'Providers must be verified to accept jobs',
                icon: Icons.verified_outlined, // Material icon
              ),

              const SizedBox(height: 24),

              // Company Information Section
              const Text(
                'Company Information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A1A1A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Business details for customers and providers',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 16),

              _buildTextSetting(
                title: 'Company Name',
                controller: _companyNameController,
                hintText: 'Enter company name',
                icon: Icons.business_outlined, // Material icon
              ),

              _buildTextSetting(
                title: 'Support Phone',
                controller: _supportPhoneController,
                hintText: '+264 81 123 4567',
                keyboardType: TextInputType.phone,
                icon: Icons.phone_outlined, // Material icon
              ),

              _buildTextSetting(
                title: 'Support Email',
                controller: _supportEmailController,
                hintText: 'support@starkite.com',
                keyboardType: TextInputType.emailAddress,
                icon: Icons.mail_outline, // Material icon
              ),

              const SizedBox(height: 24),

              // Notification Settings
              const Text(
                'Notifications',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A1A1A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Configure notification preferences',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 16),

              _buildSwitchSetting(
                title: 'Push Notifications',
                value: _enableNotifications,
                onChanged: (value) => setState(() => _enableNotifications = value),
                subtitle: 'Send push notifications to users',
                icon: Icons.notifications_outlined, // Material icon
              ),

              _buildSwitchSetting(
                title: 'Email Notifications',
                value: _enableEmail,
                onChanged: (value) => setState(() => _enableEmail = value),
                subtitle: 'Send email notifications',
                icon: Icons.email_outlined, // Material icon
              ),

              _buildSwitchSetting(
                title: 'SMS Notifications',
                value: _enableSMS,
                onChanged: (value) => setState(() => _enableSMS = value),
                subtitle: 'Send SMS notifications (additional cost)',
                icon: Icons.sms_outlined, // Material icon
              ),

              const SizedBox(height: 24),

              // Safety & Security
              const Text(
                'Safety & Security',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A1A1A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Platform safety features',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 16),

              _buildSwitchSetting(
                title: 'Location Tracking',
                value: _enableLocationTracking,
                onChanged: (value) => setState(() => _enableLocationTracking = value),
                subtitle: 'Track provider location during jobs',
                icon: Icons.location_on_outlined, // Material icon
              ),

              _buildSwitchSetting(
                title: 'Job Photos',
                value: _enableJobPhotos,
                onChanged: (value) => setState(() => _enableJobPhotos = value),
                subtitle: 'Require before/after job photos',
                icon: Icons.photo_camera_outlined, // Material icon
              ),

              _buildSwitchSetting(
                title: 'Reviews & Ratings',
                value: _enableReviews,
                onChanged: (value) => setState(() => _enableReviews = value),
                subtitle: 'Allow customers to rate providers',
                icon: Icons.star_outline, // Material icon
              ),

              _buildSwitchSetting(
                title: 'Dispute Resolution',
                value: _enableDisputeResolution,
                onChanged: (value) => setState(() => _enableDisputeResolution = value),
                subtitle: 'Enable dispute handling system',
                icon: Icons.gavel_outlined, // Material icon
              ),

              const SizedBox(height: 32),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _showExportDialog,
                      icon: const Icon(Icons.download_outlined), // Material icon
                      label: const Text('Export Settings'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _showResetConfirmation,
                      icon: const Icon(Icons.restart_alt_outlined), // Material icon
                      label: const Text('Reset All'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Save Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveSettings,
                  icon: _isSaving
                      ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(Icons.save_outlined), // Material icon
                  label: Text(_isSaving ? 'Saving...' : 'Save All Changes'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A5C36),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Logout Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await _supabase.auth.signOut();
                  },
                  icon: const Icon(Icons.logout_outlined), // Material icon
                  label: const Text('Logout'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    side: BorderSide(color: Colors.red.shade300),
                  ),
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _adminNameController.dispose();
    _adminEmailController.dispose();
    _supportPhoneController.dispose();
    _supportEmailController.dispose();
    _companyNameController.dispose();
    super.dispose();
  }
}