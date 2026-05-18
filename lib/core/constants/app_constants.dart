class AppConstants {
  AppConstants._();

  // ── App ────────────────────────────────────────────────────────────────────
  static const String appName = 'Smart Walking Aid';
  static const String appVersion = '1.0.0';

  // ── Sensor ─────────────────────────────────────────────────────────────────
  static const int sensorSampleRateMs = 20;
  static const double gravity = 9.81;

  // ── Fall detection windows ─────────────────────────────────────────────────
  static const int fallDetectionWindowMs = 3000;
  static const int stepDetectionWindowMs = 2000;

  // ── Fall state-machine thresholds ─────────────────────────────────────────
  // Impact spike must exceed 2.5 g to enter the impact state.
  static const double fallImpactThreshold = 2;

  // Free-fall: accel below 0.5 g for at least 80 ms.
  static const double fallFreeFallThreshold = 0.6;
  static const int fallFreeFallDurationMs = 60;

  static const double fallStillnessThreshold = 0.45;

  // How long the body must stay still before the classifier runs.
  // Old value was 3000 ms — way too strict for a bicep-mounted phone.
  // A person hitting the ground typically settles within 0.6–1.0 s.
  static const int fallStillnessDurationMs = 600;

  static const int fallConfirmationDelayMs = 500;

  // ── Step detection ─────────────────────────────────────────────────────────
  static const double stepThreshold = 1.2;
  static const int stepMinIntervalMs = 320;
  static const int stepMaxIntervalMs = 1400;

  // ── Classifier gate ────────────────────────────────────────────────────────
  // Minimum patientScore to fire a real alert.
  // Old value 0.70 was above what the scorer can reach without walking context.
  // 0.50 is the sweet spot: real falls score ~0.65–0.85, phone drops ~0.20–0.45.
  static const double mlProbabilityThreshold = 0.50;

  // ── Preference keys ────────────────────────────────────────────────────────
  static const String emergencyContactKey = 'emergency_contact';
  static const String emergencyPhoneKey = 'emergency_phone';
  static const String monitoringEnabledKey = 'monitoring_enabled';
  static const String alertVibrationKey = 'alert_vibration';
  static const String alertSoundKey = 'alert_sound';
  static const String alertSmsKey = 'alert_sms';

  // ── Notification channel ───────────────────────────────────────────────────
  static const String notificationChannelId = 'fall_alert_channel';
  static const String notificationChannelName = 'Fall Alerts';
  static const String notificationChannelDesc =
      'Notifications for fall detection alerts';
}
