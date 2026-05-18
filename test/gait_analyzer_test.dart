import 'package:flutter_test/flutter_test.dart';
import 'package:smart_walking_aid/core/constants/app_constants.dart';
import 'package:smart_walking_aid/core/constants/sensor_data.dart';
import 'package:smart_walking_aid/core/utils/gait_analyzer.dart';

ImuData _imu({
  required DateTime t,
  required double accelG,
  required double gyro,
}) {
  return ImuData(
    accelerationX: accelG * AppConstants.gravity,
    accelerationY: 0,
    accelerationZ: 0,
    gyroscopeX: gyro,
    gyroscopeY: 0,
    gyroscopeZ: 0,
    magnitude: accelG * AppConstants.gravity,
    timestamp: t,
  );
}

void main() {
  group('GaitAnalyzer', () {
    test('does not count steps while phone is held still', () {
      final gait = GaitAnalyzer();
      var t = DateTime(2026, 1, 1, 0, 0, 0);

      for (int i = 0; i < 240; i++) {
        final accel = i.isEven ? 1.01 : 0.99;
        final gyro = i.isEven ? 0.07 : 0.11;
        gait.processImuData(_imu(t: t, accelG: accel, gyro: gyro));
        t = t.add(const Duration(milliseconds: 20));
      }

      expect(gait.stepCount, 0);
      expect(gait.gaitStability, closeTo(1.0, 0.001));
    });

    test('counts steps during walking-like signal', () {
      final gait = GaitAnalyzer();
      var t = DateTime(2026, 1, 1, 0, 5, 0);

      for (int step = 0; step < 20; step++) {
        gait.processImuData(_imu(t: t, accelG: 1.00, gyro: 0.45));
        t = t.add(const Duration(milliseconds: 120));

        gait.processImuData(_imu(t: t, accelG: 1.28, gyro: 0.70));
        t = t.add(const Duration(milliseconds: 120));

        gait.processImuData(_imu(t: t, accelG: 0.84, gyro: 0.38));
        t = t.add(const Duration(milliseconds: 180));
      }

      expect(gait.stepCount, greaterThan(5));
      expect(gait.gaitStability, greaterThan(0.55));
    });
  });
}
