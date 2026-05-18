import 'dart:developer';
import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vibration/vibration.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants/app_constants.dart';
import 'twilio_service.dart';

class AlertService {
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final TwilioService _twilio = TwilioService();

  bool _isInitialized = false;
  bool _hasVibrator = false;
  bool _alertVibration = true;
  bool _alertSound = true;
  bool _alertSms = true;
  String _emergencyName = '';
  String _emergencyPhone = '';

  bool get alertVibration => _alertVibration;
  bool get alertSound => _alertSound;
  bool get alertSms => _alertSms;
  String get emergencyName => _emergencyName;
  String get emergencyPhone => _emergencyPhone;

  Future<void> initialize() async {
    if (_isInitialized) return;

    final androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    final iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    final initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    _hasVibrator = await Vibration.hasVibrator();

    await _loadSettings();
    _isInitialized = true;
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _alertVibration = prefs.getBool(AppConstants.alertVibrationKey) ?? true;
    _alertSound = prefs.getBool(AppConstants.alertSoundKey) ?? true;
    _alertSms = prefs.getBool(AppConstants.alertSmsKey) ?? true;
    _emergencyName = prefs.getString(AppConstants.emergencyContactKey) ?? '';
    _emergencyPhone = prefs.getString(AppConstants.emergencyPhoneKey) ?? '';
  }

  void _onNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == 'fall_detected') {
      _triggerEmergencyCall();
    }
  }

  Future<void> triggerFallAlert({
    String? patientId,
    String? patientName,
  }) async {
    log(
      '[ALERT] triggerFallAlert called: patientId=$patientId, patientName=$patientName',
    );
    log('[ALERT] _alertSms=$_alertSms, _emergencyPhone=$_emergencyPhone');

    if (_alertVibration && _hasVibrator) {
      await Vibration.vibrate(
        pattern: [0, 500, 200, 500, 200, 500],
        repeat: -1,
      );
    }

    if (_alertSound) {
      await _showNotification();
    }

    final uid = patientId ?? '';
    final name =
        (patientName?.isNotEmpty ?? false) ? patientName! : _emergencyName;

    log('[ALERT] uid="$uid", name="$name"');

    if (uid.isNotEmpty) {
      log('[ALERT] Querying caregivers for patientId=$uid');
      final caregiverCount = await _notifyCaregivers(
        uid,
        name.isNotEmpty ? name : 'Patient',
      );
      log('[ALERT] SMS sent to $caregiverCount caregivers');

      if (caregiverCount == 0 && _alertSms && _emergencyPhone.isNotEmpty) {
        log('[ALERT] No caregivers, sending fallback SMS to $_emergencyPhone');
        await _sendFallbackSms(name.isNotEmpty ? name : 'Patient');
      } else if (caregiverCount == 0) {
        log(
          '[ALERT] No caregivers linked AND no emergency phone set — SMS SKIPPED',
        );
      }
    } else {
      log('[ALERT] No patientId provided');
      if (_alertSms && _emergencyPhone.isNotEmpty) {
        log('[ALERT] Sending fallback SMS to $_emergencyPhone');
        await _sendFallbackSms(name.isNotEmpty ? name : 'Patient');
      } else {
        log('[ALERT] No patientId AND no emergency phone — SMS SKIPPED');
      }
    }
  }

  Future<int> _notifyCaregivers(String patientId, String patientName) async {
    log('[ALERT] _notifyCaregivers: looking up patientId=$patientId');
    final linksSnapshot =
        await FirebaseFirestore.instance
            .collection('patient_caregiver_links')
            .where('patientId', isEqualTo: patientId)
            .get();

    log('[ALERT] Found ${linksSnapshot.docs.length} caregiver link(s)');

    if (linksSnapshot.docs.isEmpty) {
      log('[ALERT] No linked caregivers found for patient: $patientId');
      return 0;
    }

    int sentCount = 0;
    for (final linkDoc in linksSnapshot.docs) {
      final caregiverId = linkDoc.data()['caregiverId'] as String?;

      if (caregiverId == null || caregiverId.isEmpty) {
        log('[ALERT] Skipping invalid caregiver link: missing caregiverId');
        continue;
      }
      log('[ALERT] Fetching caregiver doc: $caregiverId');
      final caregiverDoc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(caregiverId)
              .get();

      if (!caregiverDoc.exists) {
        log('[ALERT] Caregiver doc $caregiverId does not exist');
        continue;
      }

      final caregiverPhone = caregiverDoc.data()?['phone'] as String?;
      final caregiverName = caregiverDoc.data()?['name'] as String?;

      log('[ALERT] Caregiver: name=$caregiverName, phone=$caregiverPhone');

      if (caregiverPhone == null || caregiverPhone.isEmpty) {
        log('[ALERT] Skipping caregiver $caregiverName: no phone number');
        continue;
      }

      try {
        log('[ALERT] Attempting Twilio SMS to $caregiverPhone');
        await _twilio.sendSms(
          to: caregiverPhone,
          body:
              'FALL ALERT: $patientName has fallen. Immediate attention needed.',
        );
        sentCount++;
        log(
          '[ALERT] SMS sent successfully to $caregiverName ($caregiverPhone)',
        );
      } catch (e) {
        log('[ALERT] Twilio SMS FAILED for $caregiverName: $e');

        final uri = Uri(
          scheme: 'sms',
          path: caregiverPhone,
          queryParameters: {
            'body':
                'FALL ALERT: $patientName has fallen. Immediate attention needed.',
          },
        );

        if (await canLaunchUrl(uri)) {
          await launchUrl(uri);
          sentCount++;
          log('[ALERT] Opened manual SMS app for $caregiverName');
        }
      }
    }
    return sentCount;
  }

  Future<void> _showNotification() async {
    const androidDetails = AndroidNotificationDetails(
      AppConstants.notificationChannelId,
      AppConstants.notificationChannelName,
      channelDescription: AppConstants.notificationChannelDesc,
      importance: Importance.max,
      priority: Priority.high,
      ongoing: true,
      autoCancel: false,
      playSound: true,
      enableVibration: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(
      0,
      'Fall Detected!',
      'Tap to call emergency services',
      details,
      payload: 'fall_detected',
    );
  }

  Future<void> cancelAlert() async {
    await Vibration.cancel();
    await _notifications.cancel(0);
  }

  Future<void> _sendFallbackSms(String patientName) async {
    try {
      await _twilio.sendSms(
        to: _emergencyPhone,
        body:
            'FALL ALERT: $patientName has fallen. Immediate attention needed.',
      );
    } catch (e) {
      await _sendManualSms();
    }
  }

  Future<void> _sendManualSms() async {
    if (_emergencyPhone.isEmpty) return;

    final uri = Uri(
      scheme: 'sms',
      path: _emergencyPhone,
      queryParameters: {
        'body':
            'FALL DETECTED! I need help immediately. This is an automated message from Smart Walking Aid app.',
      },
    );

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _triggerEmergencyCall() async {
    if (_emergencyPhone.isEmpty) return;

    final uri = Uri(scheme: 'tel', path: _emergencyPhone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> makeEmergencyCall() async {
    await _triggerEmergencyCall();
  }

  Future<void> setAlertVibration(bool value) async {
    _alertVibration = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.alertVibrationKey, value);
  }

  Future<void> setAlertSound(bool value) async {
    _alertSound = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.alertSoundKey, value);
  }

  Future<void> setAlertSms(bool value) async {
    _alertSms = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.alertSmsKey, value);
  }

  Future<void> setEmergencyContact(String name, String phone) async {
    _emergencyName = name;
    _emergencyPhone = phone;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.emergencyContactKey, name);
    await prefs.setString(AppConstants.emergencyPhoneKey, phone);
  }

  Future<void> testAlert() async {
    if (_hasVibrator) {
      await Vibration.vibrate(duration: 200);
    }
    await _showNotification();
  }

  Future<void> requestPermissions() async {
    final android =
        _notifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
    await android?.requestNotificationsPermission();
  }
}
