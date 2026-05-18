import 'dart:developer';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../../../../features/fall_detection/presentation/bloc/fall_detection_bloc.dart';
import '../../../../features/fall_detection/presentation/bloc/fall_detection_event.dart';
import '../../../../features/fall_detection/presentation/bloc/fall_detection_state.dart';
import '../../../../core/services/sensor_service.dart';
import '../../../../core/utils/fall_detector.dart';
import '../../../../core/utils/gait_analyzer.dart';
import '../../../../core/services/alert_service.dart';
import '../../../../core/services/caregiver_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../shared/models/fall_event_model.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/theme/app_theme.dart';
import '../widgets/status_card.dart';
import '../widgets/activity_summary_card.dart';
import '../widgets/alert_button.dart';
import '../../../../features/settings/presentation/screens/settings_screen.dart';
import '../../../../features/gait_analysis/presentation/screens/gait_report_screen.dart';
import '../../../../features/patient/presentation/screens/patient_profile_screen.dart';

class HomeScreen extends StatefulWidget {
  final String userId;
  const HomeScreen({super.key, required this.userId});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late FallDetectionBloc _bloc;
  late AlertService _alertService;
  late CaregiverService _caregiverService;
  late FallDetector _fallDetector;
  final _authService = AuthService();
  String _patientName = 'Patient';

  @override
  void initState() {
    super.initState();
    _alertService = AlertService();
    _alertService.initialize();
    _caregiverService = CaregiverService();
    final sensorService = SensorService();
    final gaitAnalyzer = GaitAnalyzer();
    _fallDetector = FallDetector(gaitAnalyzer: gaitAnalyzer);
    _bloc = FallDetectionBloc(
      sensorService: sensorService,
      fallDetector: _fallDetector,
      gaitAnalyzer: gaitAnalyzer,
      alertService: _alertService,
      patientId: widget.userId,
      patientName: 'Patient',
    );
    _loadPatientName();
    // Write to Firestore ONLY when monitoring status actually changes.
    // The BLoC emits state on every IMU sample (~50–100 Hz); writing on
    // each emit blew through Firebase's 20K/day free quota in minutes.
    bool? lastWritten;
    _bloc.stream.listen((state) {
      final isMonitoring =
          state.status == FallDetectionStatus.monitoring ||
          state.status == FallDetectionStatus.fallDetected;
      if (isMonitoring != lastWritten) {
        lastWritten = isMonitoring;
        _caregiverService.updatePatientStatus(widget.userId, isMonitoring);
      }
    });
  }

  void _loadPatientName() async {
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.userId)
              .get();
      if (!mounted) return;
      if (doc.exists) {
        final user = UserModel.fromFirestore(doc);
        setState(
          () => _patientName = user.name.isNotEmpty ? user.name : 'Patient',
        );
        _bloc.updatePatientName(_patientName);
      }
    } catch (e) {
      log('[HOME] Failed to load patient name: $e');
    }
  }

  Future<void> _writeFallEvent(
    String severity, {
    required bool isSimulated,
    String? location,
  }) async {
    final eventId = const Uuid().v4();
    final event = FallEventModel(
      eventId: eventId,
      patientId: widget.userId,
      patientName: _patientName.isNotEmpty ? _patientName : 'Patient',
      timestamp: DateTime.now(),
      severity: severity,
      isSimulated: isSimulated,
      location: location,
    );
    await FirebaseFirestore.instance
        .collection('fall_events')
        .doc(eventId)
        .set(event.toMap());
  }

  Future<void> _simulateFall() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _SimulateFallDialog(),
    );
    if (result != null && mounted) {
      final severity = result['severity'] as String;
      final location = result['location'] as String?;
      await _writeFallEvent(severity, isSimulated: true, location: location);
      await _alertService.triggerFallAlert(
        patientId: widget.userId,
        patientName: _patientName,
      );
      if (!mounted) return;
      // Flip the home screen UI into the red FALL DETECTED state so the
      // demo shows the alert panel, header glow, and "I'm OK" button.
      _bloc.add(const SimulatedFallEvent(confidence: 0.92));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.warning_rounded, color: Colors.white),
              const SizedBox(width: 12),
              Flexible(
                child: Text('Simulated alert sent! (Severity: $severity)'),
              ),
            ],
          ),
          backgroundColor: AppTheme.accentOrange,
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  Future<void> _signOut() async {
    await _authService.signOut();
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  void dispose() {
    _bloc.close();
    _caregiverService.updatePatientStatus(widget.userId, false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bloc,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundDark,
        appBar: AppBar(
          backgroundColor: AppTheme.backgroundDark,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Smart Walking Aid'),
              Text(_patientName, style: AppTheme.caption),
            ],
          ),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: AppTheme.textPrimary),
              color: AppTheme.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onSelected: (value) {
                switch (value) {
                  case 'simulate':
                    _simulateFall();
                    break;
                  case 'profile':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => PatientProfileScreen(userId: widget.userId),
                      ),
                    );
                    break;
                  case 'settings':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => SettingsScreen(alertService: _alertService),
                      ),
                    );
                    break;
                  case 'logout':
                    _signOut();
                    break;
                }
              },
              itemBuilder:
                  (_) => [
                    _menuItem(
                      'simulate',
                      Icons.bug_report_outlined,
                      'Simulate Fall',
                    ),
                    _menuItem(
                      'profile',
                      Icons.person_outline_rounded,
                      'Profile',
                    ),
                    _menuItem('settings', Icons.settings_outlined, 'Settings'),
                    _menuItem('logout', Icons.logout_rounded, 'Logout'),
                  ],
            ),
          ],
        ),
        body: BlocBuilder<FallDetectionBloc, FallDetectionState>(
          builder: (context, state) {
            final isMonitoring =
                state.status == FallDetectionStatus.monitoring ||
                state.status == FallDetectionStatus.fallDetected;
            final isFall = state.status == FallDetectionStatus.fallDetected;

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _HeaderCard(isMonitoring: isMonitoring, isFall: isFall),
                  const SizedBox(height: 14),
                  StatusCard(
                    isMonitoring: isMonitoring,
                    isAccelerometerAvailable: state.isAccelerometerAvailable,
                    isGyroscopeAvailable: state.isGyroscopeAvailable,
                  ),
                  const SizedBox(height: 14),
                  ActivitySummaryCard(
                    stepCount: state.stepCount,
                    cadence: state.cadence,
                    gaitStability: state.gaitStability,
                  ),
                  if (isFall) ...[
                    const SizedBox(height: 14),
                    AlertButton(
                      onEmergencyCall: _alertService.makeEmergencyCall,
                    ),
                  ],
                  const SizedBox(height: 14),
                  _MonitoringButton(
                    isMonitoring: isMonitoring,
                    onTap:
                        () => _bloc.add(
                          isMonitoring
                              ? StopMonitoringEvent()
                              : StartMonitoringEvent(),
                        ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _SecondaryButton(
                          label: 'Simulate Fall',
                          icon: Icons.warning_amber_rounded,
                          color: AppTheme.accentOrange,
                          onTap: _simulateFall,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SecondaryButton(
                          label: 'Gait Report',
                          icon: Icons.analytics_outlined,
                          color: AppTheme.accentTeal,
                          onTap:
                              () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => GaitReportScreen(bloc: _bloc),
                                ),
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.textSecondary),
          const SizedBox(width: 12),
          Text(label, style: AppTheme.bodyLarge),
        ],
      ),
    );
  }
}

// ── Sub-widgets ────────────────────────────────────────────────────────────

class _HeaderCard extends StatelessWidget {
  final bool isMonitoring;
  final bool isFall;
  const _HeaderCard({required this.isMonitoring, required this.isFall});

  @override
  Widget build(BuildContext context) {
    final gradient = isFall ? AppTheme.alertGradient : AppTheme.primaryGradient;
    final glowColor = isFall ? AppTheme.errorColor : AppTheme.primaryColor;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient:
            isMonitoring
                ? gradient
                : const LinearGradient(
                  colors: [Color(0xFF1E2C3A), Color(0xFF243447)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color:
              isMonitoring
                  ? Colors.white.withValues(alpha: 0.15)
                  : Colors.white.withValues(alpha: 0.06),
        ),
        boxShadow:
            isMonitoring
                ? [
                  BoxShadow(
                    color: glowColor.withValues(alpha: 0.35),
                    blurRadius: 28,
                    offset: const Offset(0, 8),
                  ),
                ]
                : [],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              isFall
                  ? Icons.warning_rounded
                  : isMonitoring
                  ? Icons.shield_rounded
                  : Icons.shield_outlined,
              size: 30,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isFall
                      ? 'FALL DETECTED'
                      : isMonitoring
                      ? 'Monitoring Active'
                      : 'Not Monitoring',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isMonitoring
                      ? 'Your caregiver is watching over you'
                      : 'Tap Start Monitoring to enable protection',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                  softWrap: true,
                ),
              ],
            ),
          ),
          if (isMonitoring) ...[
            const SizedBox(width: 12),
            Column(
              children: [
                const LiveDot(color: Colors.white, size: 8),
                const SizedBox(height: 4),
                Text(
                  'LIVE',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: Colors.white.withValues(alpha: 0.8),
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MonitoringButton extends StatelessWidget {
  final bool isMonitoring;
  final VoidCallback onTap;
  const _MonitoringButton({required this.isMonitoring, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          gradient:
              isMonitoring
                  ? const LinearGradient(
                    colors: [AppTheme.errorColor, Color(0xFFFF6B6B)],
                  )
                  : AppTheme.primaryGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: (isMonitoring
                      ? AppTheme.errorColor
                      : AppTheme.primaryColor)
                  .withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isMonitoring ? Icons.stop_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: 10),
            Text(
              isMonitoring ? 'Stop Monitoring' : 'Start Monitoring',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _SecondaryButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Simulate Fall Dialog ───────────────────────────────────────────────────

class _SimulateFallDialog extends StatefulWidget {
  const _SimulateFallDialog();
  @override
  State<_SimulateFallDialog> createState() => _SimulateFallDialogState();
}

class _SimulateFallDialogState extends State<_SimulateFallDialog> {
  String _severity = 'high';
  String _location = 'Living Room';
  final _locationController = TextEditingController(text: 'Living Room');

  final _severities = ['low', 'medium', 'high'];
  final _locations = [
    {'label': 'Living Room', 'icon': Icons.weekend},
    {'label': 'Bedroom', 'icon': Icons.bed},
    {'label': 'Bathroom', 'icon': Icons.bathtub},
    {'label': 'Kitchen', 'icon': Icons.kitchen},
    {'label': 'Hallway', 'icon': Icons.directions_walk},
    {'label': 'Outdoors', 'icon': Icons.park},
  ];

  Color _severityColor(String s) =>
      s == 'high'
          ? AppTheme.errorColor
          : s == 'medium'
          ? AppTheme.accentOrange
          : AppTheme.secondaryColor;

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.surfaceCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.accentOrange.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      color: AppTheme.accentOrange,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text('Simulate Fall', style: AppTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'SEVERITY',
                style: AppTheme.caption.copyWith(letterSpacing: 1.2),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children:
                    _severities.map((s) {
                      final selected = _severity == s;
                      final color = _severityColor(s);
                      return GestureDetector(
                        onTap: () => setState(() => _severity = s),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color:
                                selected
                                    ? color
                                    : color.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color:
                                  selected
                                      ? color
                                      : color.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            s.toUpperCase(),
                            style: TextStyle(
                              color: selected ? Colors.white : color,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 20),
              Text(
                'LOCATION',
                style: AppTheme.caption.copyWith(letterSpacing: 1.2),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    _locations.map((loc) {
                      final selected = _location == loc['label'];
                      return GestureDetector(
                        onTap:
                            () => setState(
                              () => _location = loc['label'] as String,
                            ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color:
                                selected
                                    ? AppTheme.primaryColor.withValues(
                                      alpha: 0.15,
                                    )
                                    : AppTheme.surfaceElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color:
                                  selected
                                      ? AppTheme.primaryColor
                                      : Colors.white.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                loc['icon'] as IconData,
                                size: 14,
                                color:
                                    selected
                                        ? AppTheme.primaryColor
                                        : AppTheme.textMuted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                loc['label'] as String,
                                style: TextStyle(
                                  color:
                                      selected
                                          ? AppTheme.primaryColor
                                          : AppTheme.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _locationController,
                onChanged: (v) => setState(() => _location = v),
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 14,
                ),
                decoration: const InputDecoration(
                  labelText: 'Or enter custom location',
                  hintText: 'e.g., Garden',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.primaryColor.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: AppTheme.primaryColor,
                      size: 16,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Triggers the full alert pipeline including SMS to caregiver.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.accentTeal,
                        ),
                      ),
                    ),
                  ],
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
                      onPressed:
                          () => Navigator.pop(context, {
                            'severity': _severity,
                            'location': _locationController.text,
                          }),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentOrange,
                      ),
                      icon: const Icon(Icons.warning_rounded, size: 18),
                      label: const Text('Trigger'),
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
}
