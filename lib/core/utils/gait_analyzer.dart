import 'dart:math';
import '../constants/app_constants.dart';
import '../constants/sensor_data.dart';

class GaitAnalyzer {
  final List<ImuData> _buffer = [];
  final List<StepData> _steps = [];
  final int _bufferSize = 500;

  bool _isPeakDetected = false;
  double _lastPeakValue = 0;
  DateTime? _lastStepTime;
  double _stability = 1.0;

  int get stepCount => _steps.length;

  /// Steps-per-minute using fractional minutes so short walks give real values.
  double get cadence {
    if (_steps.length < 2) return 0;
    final duration = _steps.last.timestamp.difference(_steps.first.timestamp);
    final minutes = duration.inMilliseconds / 60000.0;
    if (minutes <= 0) return 0;
    return (_steps.length - 1) / minutes;
  }

  /// Coefficient-of-variation of step intervals, clamped to [0.0, 1.0].
  /// 1.0 = perfectly regular gait, 0.0 = completely irregular.
  double get gaitStability => _stability;

  List<StepData> get steps => List.unmodifiable(_steps);

  /// Last [count] raw IMU samples — used by FallDetector for pre-fall context.
  List<ImuData> recentBuffer([int count = 150]) {
    final start = max(0, _buffer.length - count);
    return List.unmodifiable(_buffer.sublist(start));
  }

  void processImuData(ImuData data) {
    _buffer.add(data);
    if (_buffer.length > _bufferSize) _buffer.removeAt(0);
    _detectStep(data);
  }

  void _detectStep(ImuData data) {
    final accelG = data.accelerationMagnitude / AppConstants.gravity;
    final magnitude = data.accelerationMagnitude;
    final gyroMag = _gyroMag(data);
    final now = data.timestamp;

    if (_isStationary()) return;

    // ── Reject non-step shocks (falls, hard knocks) ────────────────────────
    if (accelG > 2.2 || gyroMag > 5.0) {
      _lastPeakValue = 0;
      _isPeakDetected = false;
      return;
    }

    // ── Thresholds ─────────────────────────────────────────────────────────
    // stepPeakG: minimum peak to count as a step candidate.
    // resetG:    hysteresis — wait until accel drops this far before committing.
    //            Wide gap (0.90 vs 1.12) prevents noise dips from firing twice.
    const double stepPeakG = 1.16;
    const double resetG = 0.90;
    // Gyro requirement disabled for devices without a hardware gyroscope.
    // Step detection relies on accel peak + prominence + interval validation.
    const double minGyroForStep = 0.0;
    const double minPeakProminenceG = 0.12;

    if (!_isPeakDetected) {
      if (accelG > stepPeakG) {
        if (magnitude > _lastPeakValue) _lastPeakValue = magnitude;
        return;
      }

      if (_lastPeakValue > stepPeakG * AppConstants.gravity &&
          accelG < resetG) {
        final prominenceG = _peakProminenceG();
        if (prominenceG < minPeakProminenceG || gyroMag < minGyroForStep) {
          _isPeakDetected = true;
          _lastPeakValue = 0;
          return;
        }

        if (_lastStepTime == null) {
          // First peak only anchors time — need two peaks for an interval.
          _lastStepTime = now;
        } else {
          final interval = now.difference(_lastStepTime!).inMilliseconds;

          if (interval >= 360 && interval <= 1200) {
            _addStep(now, _lastPeakValue, gyroMag);
            _lastStepTime = now;
          } else if (interval > AppConstants.stepMaxIntervalMs) {
            // Person stopped then restarted — reset anchor.
            _lastStepTime = now;
          }
          // interval < min → noise spike, ignore
        }

        _isPeakDetected = true;
        _lastPeakValue = 0;
      }
    } else {
      if (accelG < resetG) _isPeakDetected = false;
    }
  }

  double _gyroMag(ImuData d) => sqrt(
    d.gyroscopeX * d.gyroscopeX +
        d.gyroscopeY * d.gyroscopeY +
        d.gyroscopeZ * d.gyroscopeZ,
  );

  void _addStep(
    DateTime timestamp,
    double peakMagnitude,
    double gyroMagnitude,
  ) {
    _steps.add(
      StepData(
        timestamp: timestamp,
        peakMagnitude: peakMagnitude,
        gyroMagnitude: gyroMagnitude,
      ),
    );
    if (_steps.length > 1000) _steps.removeAt(0);
    _stability = _computeRecentStability();
  }

  bool _isStationary() {
    if (_buffer.length < 20) return false;
    final recent = _buffer.sublist(_buffer.length - 20);

    double sumG = 0;
    double sumGyro = 0;
    for (final d in recent) {
      sumG += d.accelerationMagnitude / AppConstants.gravity;
      sumGyro += _gyroMag(d);
    }

    final meanG = sumG / recent.length;
    final meanGyro = sumGyro / recent.length;
    return meanG > 0.93 && meanG < 1.07 && meanGyro < 0.22;
  }

  double _peakProminenceG() {
    if (_buffer.length < 12) return 0;
    final recent = _buffer.sublist(_buffer.length - 12);
    double minG = double.infinity;
    for (final d in recent) {
      final g = d.accelerationMagnitude / AppConstants.gravity;
      if (g < minG) minG = g;
    }
    final peakG = _lastPeakValue / AppConstants.gravity;
    return peakG - minG;
  }

  double _computeRecentStability() {
    if (_steps.length < 3) return _stability;

    final startStep = max(0, _steps.length - 16);
    final intervals = <int>[];
    for (int i = startStep + 1; i < _steps.length; i++) {
      intervals.add(
        _steps[i].timestamp.difference(_steps[i - 1].timestamp).inMilliseconds,
      );
    }

    if (intervals.length < 2) return _stability;

    final mean = intervals.reduce((a, b) => a + b) / intervals.length;
    if (mean <= 0) return _stability;

    double variance = 0;
    for (final iv in intervals) {
      variance += pow(iv - mean, 2).toDouble();
    }
    variance /= intervals.length;

    final cv = sqrt(variance) / mean;
    final raw = max(0.0, min(1.0, 1.0 - cv));
    return _stability * 0.55 + raw * 0.45;
  }

  void reset() {
    _buffer.clear();
    _steps.clear();
    _isPeakDetected = false;
    _lastPeakValue = 0;
    _lastStepTime = null;
    _stability = 1.0;
  }

  void clearSteps() {
    _steps.clear();
    _isPeakDetected = false;
    _lastPeakValue = 0;
    _lastStepTime = null;
    _stability = 1.0;
  }
}

class StepData {
  final DateTime timestamp;
  final double peakMagnitude;
  final double gyroMagnitude;

  StepData({
    required this.timestamp,
    required this.peakMagnitude,
    required this.gyroMagnitude,
  });
}

class ActivitySummary {
  final int stepCount;
  final double cadence;
  final double stability;
  final DateTime startTime;
  final DateTime endTime;
  final Duration activeDuration;

  ActivitySummary({
    required this.stepCount,
    required this.cadence,
    required this.stability,
    required this.startTime,
    required this.endTime,
    required this.activeDuration,
  });

  factory ActivitySummary.fromGaitAnalyzer(GaitAnalyzer analyzer) {
    if (analyzer.steps.isEmpty) {
      return ActivitySummary(
        stepCount: 0,
        cadence: 0,
        stability: 1.0,
        startTime: DateTime.now(),
        endTime: DateTime.now(),
        activeDuration: Duration.zero,
      );
    }
    return ActivitySummary(
      stepCount: analyzer.stepCount,
      cadence: analyzer.cadence,
      stability: analyzer.gaitStability,
      startTime: analyzer.steps.first.timestamp,
      endTime: analyzer.steps.last.timestamp,
      activeDuration: analyzer.steps.last.timestamp.difference(
        analyzer.steps.first.timestamp,
      ),
    );
  }
}
