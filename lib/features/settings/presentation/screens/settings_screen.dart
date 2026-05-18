import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/alert_service.dart';

class SettingsScreen extends StatefulWidget {
  final AlertService alertService;

  const SettingsScreen({super.key, required this.alertService});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _alertVibration = true;
  bool _alertSound = true;
  bool _alertSms = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _nameController.text =
          prefs.getString(AppConstants.emergencyContactKey) ?? '';
      _phoneController.text =
          prefs.getString(AppConstants.emergencyPhoneKey) ?? '';
      _alertVibration = prefs.getBool(AppConstants.alertVibrationKey) ?? true;
      _alertSound = prefs.getBool(AppConstants.alertSoundKey) ?? true;
      _alertSms = prefs.getBool(AppConstants.alertSmsKey) ?? true;
    });
  }

  Future<void> _saveSettings() async {
    await widget.alertService.setEmergencyContact(
      _nameController.text,
      _phoneController.text,
    );
    await widget.alertService.setAlertVibration(_alertVibration);
    await widget.alertService.setAlertSound(_alertSound);
    await widget.alertService.setAlertSms(_alertSms);

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Settings saved')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildSectionTitle('Emergency Contact'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Contact Name',
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone Number',
                prefixIcon: Icon(Icons.phone),
              ),
            ),
            const SizedBox(height: 24),
            _buildSectionTitle('Alert Settings'),
            const SizedBox(height: 8),
            SwitchListTile(
              title: const Text('Vibration'),
              subtitle: const Text('Vibrate when fall is detected'),
              value: _alertVibration,
              onChanged: (value) => setState(() => _alertVibration = value),
            ),
            SwitchListTile(
              title: const Text('Sound'),
              subtitle: const Text('Play sound when fall is detected'),
              value: _alertSound,
              onChanged: (value) => setState(() => _alertSound = value),
            ),
            SwitchListTile(
              title: const Text('SMS Alert'),
              subtitle: const Text('Send SMS to emergency contact'),
              value: _alertSms,
              onChanged: (value) => setState(() => _alertSms = value),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () async {
                widget.alertService.requestPermissions();
                await _saveSettings();
              },
              icon: const Icon(Icons.save),
              label: const Text('Save Settings'),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => widget.alertService.testAlert(),
              icon: const Icon(Icons.notifications),
              label: const Text('Test Alert'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }
}
