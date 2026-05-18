import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/caregiver_service.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/theme/app_theme.dart';
import '../widgets/patient_status_card.dart';
import '../widgets/fall_history_list.dart';

class CaregiverDashboard extends StatefulWidget {
  final String userId;
  const CaregiverDashboard({super.key, required this.userId});

  @override
  State<CaregiverDashboard> createState() => _CaregiverDashboardState();
}

class _CaregiverDashboardState extends State<CaregiverDashboard> {
  final _authService = AuthService();
  final _caregiverService = CaregiverService();
  final _linkCodeController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  String _caregiverName = 'Caregiver';
  String _caregiverPhone = '';
  bool _savingProfile = false;

  @override
  void initState() {
    super.initState();
    _loadCaregiverInfo();
  }

  @override
  void dispose() {
    _linkCodeController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _loadCaregiverInfo() async {
    try {
      final profile = await _authService.getUserProfile();
      if (!mounted) return;
      if (profile != null) {
        setState(() {
          _caregiverName = profile.name.isNotEmpty ? profile.name : 'Caregiver';
          _caregiverPhone = profile.phone;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load profile: $e'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  Future<void> _showEditProfileDialog() async {
    _nameController.text = _caregiverName;
    _phoneController.text = _caregiverPhone;
    await showDialog(
      context: context,
      builder:
          (dialogContext) => Dialog(
            backgroundColor: AppTheme.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.edit_outlined,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text('Edit Profile', style: AppTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed:
                              _savingProfile
                                  ? null
                                  : () async {
                                    setState(() => _savingProfile = true);
                                    try {
                                      await FirebaseFirestore.instance
                                          .collection('users')
                                          .doc(widget.userId)
                                          .update({
                                            'name': _nameController.text.trim(),
                                            'phone':
                                                _phoneController.text.trim(),
                                          });
                                      if (!mounted || !dialogContext.mounted) {
                                        return;
                                      }
                                      setState(() {
                                        _caregiverName =
                                            _nameController.text.trim();
                                        _caregiverPhone =
                                            _phoneController.text.trim();
                                        _savingProfile = false;
                                      });
                                      Navigator.pop(dialogContext);
                                      ScaffoldMessenger.of(
                                        dialogContext,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text('Profile updated'),
                                          backgroundColor:
                                              AppTheme.secondaryColor,
                                        ),
                                      );
                                    } catch (_) {
                                      if (!mounted || !dialogContext.mounted) {
                                        return;
                                      }
                                      setState(() => _savingProfile = false);
                                      ScaffoldMessenger.of(
                                        dialogContext,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Failed to update profile',
                                          ),
                                          backgroundColor: AppTheme.errorColor,
                                        ),
                                      );
                                    }
                                  },
                          icon:
                              _savingProfile
                                  ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                  : const Icon(Icons.save_rounded, size: 18),
                          label: const Text('Save'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
    );
  }

  Future<void> _linkPatient(String code) async {
    final patient = await _caregiverService.findPatientByPairingCode(code);
    if (patient == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid pairing code'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
      return;
    }
    await _caregiverService.linkToPatient(patient.uid, widget.userId);
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Linked to ${patient.name}'),
          backgroundColor: AppTheme.secondaryColor,
        ),
      );
    }
  }

  Future<void> _showLinkPatientDialog() async {
    await showDialog(
      context: context,
      builder:
          (context) => Dialog(
            backgroundColor: AppTheme.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 28,
              vertical: 24,
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.accentTeal.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.add_link_rounded,
                          color: AppTheme.accentTeal,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text('Link to Patient', style: AppTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Enter the 6-character code from the patient\'s profile.',
                    style: AppTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _linkCodeController,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 6,
                    ),
                    textCapitalization: TextCapitalization.characters,
                    textAlign: TextAlign.center,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      hintText: '· · · · · ·',
                      counterText: '',
                      prefixIcon: Icon(Icons.qr_code_rounded),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            if (_linkCodeController.text.isNotEmpty) {
                              _linkPatient(_linkCodeController.text);
                            }
                          },
                          icon: const Icon(Icons.link_rounded, size: 18),
                          label: const Text('Link'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
    );
    _linkCodeController.clear();
  }

  Future<void> _signOut() async {
    await _authService.signOut();
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundDark,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundDark,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Caregiver Dashboard'),
            Text(_caregiverName, style: AppTheme.caption),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.edit_outlined,
              color: AppTheme.textSecondary,
              size: 20,
            ),
            onPressed: _showEditProfileDialog,
            tooltip: 'Edit Profile',
          ),
          IconButton(
            icon: const Icon(
              Icons.logout_rounded,
              color: AppTheme.textSecondary,
              size: 20,
            ),
            onPressed: _signOut,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: StreamBuilder<List<UserModel>>(
        stream: _caregiverService.getLinkedPatients(widget.userId),
        builder: (context, patientsSnapshot) {
          if (patientsSnapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppTheme.errorColor.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.cloud_off_rounded,
                        size: 48,
                        color: AppTheme.errorColor,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Connection Error',
                      style: AppTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      patientsSnapshot.error.toString(),
                      style: AppTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          if (patientsSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryColor),
            );
          }

          final patients = patientsSnapshot.data ?? [];

          if (patients.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppTheme.primaryColor.withValues(alpha: 0.15),
                        ),
                      ),
                      child: const Icon(
                        Icons.people_alt_outlined,
                        size: 56,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'No patients yet',
                      style: AppTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Ask the patient to share their 6-character pairing code.',
                      style: AppTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton.icon(
                      onPressed: _showLinkPatientDialog,
                      icon: const Icon(Icons.add_link_rounded),
                      label: const Text('Link to Patient'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: patients.length,
            itemBuilder: (context, index) {
              final patient = patients[index];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PatientStatusCard(
                    patient: patient,
                    caregiverId: widget.userId,
                    caregiverService: _caregiverService,
                  ),
                  const SizedBox(height: 14),
                  FallHistoryList(
                    patientId: patient.uid,
                    caregiverService: _caregiverService,
                  ),
                  const SizedBox(height: 24),
                ],
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showLinkPatientDialog,
        backgroundColor: AppTheme.primaryColor,
        icon: const Icon(Icons.add_link_rounded, color: Colors.white),
        label: const Text(
          'Add Patient',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
