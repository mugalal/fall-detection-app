import 'package:flutter_test/flutter_test.dart';
import 'package:smart_walking_aid/core/constants/app_constants.dart';
import 'package:smart_walking_aid/core/constants/sensor_data.dart';
import 'package:smart_walking_aid/core/utils/fall_detector.dart';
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
  group('FallDetector', () {
    test('emits event for a patient-fall pattern', () async {
      final gait = GaitAnalyzer();
      final detector = FallDetector(gaitAnalyzer: gait);
      final events = <FallEvent>[];

      final sub = detector.fallEventStream.listen(events.add);

      var t = DateTime(2026, 1, 1, 0, 0, 0);

      for (int i = 0; i < 8; i++) {
        detector.processImuData(_imu(t: t, accelG: 1.0, gyro: 0.35));
        t = t.add(const Duration(milliseconds: 20));
      }

      for (int i = 0; i < 5; i++) {
        detector.processImuData(_imu(t: t, accelG: 0.35, gyro: 1.3));
        t = t.add(const Duration(milliseconds: 20));
      }

      detector.processImuData(_imu(t: t, accelG: 3.2, gyro: 1.6));
      t = t.add(const Duration(milliseconds: 20));

      for (int i = 0; i < 40; i++) {
        detector.processImuData(_imu(t: t, accelG: 1.0, gyro: 0.12));
        t = t.add(const Duration(milliseconds: 20));
      }

      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(events, isNotEmpty);
      expect(events.first.classification, FallClassification.patientFall);

      await sub.cancel();
      detector.dispose();
    });

    test('does not emit event for a phone-drop pattern', () async {
      final gait = GaitAnalyzer();
      final detector = FallDetector(gaitAnalyzer: gait);
      final events = <FallEvent>[];

      final sub = detector.fallEventStream.listen(events.add);

      var t = DateTime(2026, 1, 1, 0, 1, 0);

      for (int i = 0; i < 14; i++) {
        final gyro = i.isEven ? 4.2 : 0.15;
        detector.processImuData(_imu(t: t, accelG: 0.25, gyro: gyro));
        t = t.add(const Duration(milliseconds: 20));
      }

      detector.processImuData(_imu(t: t, accelG: 3.8, gyro: 2.7));
      t = t.add(const Duration(milliseconds: 20));

      for (int i = 0; i < 45; i++) {
        detector.processImuData(_imu(t: t, accelG: 1.0, gyro: 0.08));
        t = t.add(const Duration(milliseconds: 20));
      }

      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(events, isEmpty);

      await sub.cancel();
      detector.dispose();
    });

    test(
      'does not emit event for a direct phone slam then stillness',
      () async {
        final gait = GaitAnalyzer();
        final detector = FallDetector(gaitAnalyzer: gait);
        final events = <FallEvent>[];

        final sub = detector.fallEventStream.listen(events.add);

        var t = DateTime(2026, 1, 1, 0, 1, 30);

        for (int i = 0; i < 25; i++) {
          detector.processImuData(_imu(t: t, accelG: 1.0, gyro: 0.05));
          t = t.add(const Duration(milliseconds: 20));
        }

        detector.processImuData(_imu(t: t, accelG: 3.1, gyro: 1.4));
        t = t.add(const Duration(milliseconds: 20));

        for (int i = 0; i < 45; i++) {
          detector.processImuData(_imu(t: t, accelG: 1.0, gyro: 0.04));
          t = t.add(const Duration(milliseconds: 20));
        }

        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(events, isEmpty);

        await sub.cancel();
        detector.dispose();
      },
    );

    test(
      'does not emit event when phone slips while user was walking',
      () async {
        final gait = GaitAnalyzer();
        final detector = FallDetector(gaitAnalyzer: gait);
        final events = <FallEvent>[];

        final sub = detector.fallEventStream.listen(events.add);

        var t = DateTime(2026, 1, 1, 0, 1, 45);

        for (int step = 0; step < 14; step++) {
          final samples = [
            _imu(t: t, accelG: 1.00, gyro: 0.45),
            _imu(
              t: t.add(const Duration(milliseconds: 120)),
              accelG: 1.28,
              gyro: 0.70,
            ),
            _imu(
              t: t.add(const Duration(milliseconds: 240)),
              accelG: 0.84,
              gyro: 0.38,
            ),
          ];

          for (final sample in samples) {
            gait.processImuData(sample);
            detector.processImuData(sample);
          }
          t = t.add(const Duration(milliseconds: 420));
        }

        for (int i = 0; i < 16; i++) {
          final gyro = i.isEven ? 4.5 : 0.2;
          detector.processImuData(_imu(t: t, accelG: 0.28, gyro: gyro));
          t = t.add(const Duration(milliseconds: 20));
        }

        detector.processImuData(_imu(t: t, accelG: 3.7, gyro: 2.8));
        t = t.add(const Duration(milliseconds: 20));

        for (int i = 0; i < 45; i++) {
          detector.processImuData(_imu(t: t, accelG: 1.0, gyro: 0.05));
          t = t.add(const Duration(milliseconds: 20));
        }

        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(events, isEmpty);

        await sub.cancel();
        detector.dispose();
      },
    );

    test(
      'emits event for a stumble followed by impact and stillness',
      () async {
        final gait = GaitAnalyzer();
        final detector = FallDetector(gaitAnalyzer: gait);
        final events = <FallEvent>[];

        final sub = detector.fallEventStream.listen(events.add);

        var t = DateTime(2026, 1, 1, 0, 1, 55);

        for (int i = 0; i < 18; i++) {
          final gyro = i.isEven ? 1.25 : 1.45;
          detector.processImuData(_imu(t: t, accelG: 1.18, gyro: gyro));
          t = t.add(const Duration(milliseconds: 20));
        }

        detector.processImuData(_imu(t: t, accelG: 3.0, gyro: 1.5));
        t = t.add(const Duration(milliseconds: 20));

        for (int i = 0; i < 45; i++) {
          detector.processImuData(_imu(t: t, accelG: 1.0, gyro: 0.10));
          t = t.add(const Duration(milliseconds: 20));
        }

        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(events, isNotEmpty);
        expect(events.first.classification, FallClassification.patientFall);

        await sub.cancel();
        detector.dispose();
      },
    );

    test('does not emit event for normal motion', () async {
      final gait = GaitAnalyzer();
      final detector = FallDetector(gaitAnalyzer: gait);
      final events = <FallEvent>[];

      final sub = detector.fallEventStream.listen(events.add);

      var t = DateTime(2026, 1, 1, 0, 2, 0);
      for (int i = 0; i < 120; i++) {
        final accelG = i.isEven ? 1.06 : 0.94;
        final gyro = i.isEven ? 0.55 : 0.30;
        detector.processImuData(_imu(t: t, accelG: accelG, gyro: gyro));
        t = t.add(const Duration(milliseconds: 20));
      }

      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(events, isEmpty);

      await sub.cancel();
      detector.dispose();
    });
  });
}
