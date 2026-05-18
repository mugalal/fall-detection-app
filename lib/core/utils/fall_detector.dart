import 'dart:developer' as developer;
import 'dart:async';
import 'dart:math';
import '../constants/app_constants.dart';
import '../constants/sensor_data.dart';
import 'gait_analyzer.dart';

enum FallState { normal, freeFall, impact, stillness, confirmed }

enum FallClassification { normal, patientFall, phoneDrop, uncertainImpact }

// ─────────────────────────────────────────────────────────────────────────────
// How the classifier works
// ─────────────────────────────────────────────────────────────────────────────
//
// State machine:   normal → freeFall → impact → stillness → confirmed
//                  normal ──────────────────→ impact (direct-impact path)
//
// At "confirmed" the IMU buffer is split into three phases around the peak:
//   preWindow  : samples before the impact spike  → rotation, activity
//   peak       : the impact sample itself          → accel magnitude
//   postWindow : samples after the spike           → stillness streak
//
// PatientScore (max ~1.0 without walking context, ~1.15 with):
//   +0.22  strong impact (≥2.3 g)
//   +0.05  very strong impact bonus (≥3.0 g)
//   +0.30  post-impact stillness streak (streak-based, not ratio)
//   +0.22  directional pre-impact rotation (body arc vs phone tumble)
//   +0.12  pre-impact body-like movement
//   +0.18  gait context (was walking before fall) — bonus when available
//   +0.04  variance / maxGyro micro-bonuses
//
// PhoneDropScore (max ~1.05):
//   +0.25  high low-G ratio (long free-fall = dropped from height)
//   +0.10  very high low-G ratio bonus
//   +0.28  strong impact with no pre-motion (desk drop)
//   +0.28  chaotic pre-impact rotation (phone tumbling)
//   +0.22  quiet landing with no body movement
//   −0.25  penalty if person was walking (phones don't walk)
//
// Decision:
//   patientFall  : patientScore ≥ threshold AND patientScore ≥ phoneDropScore+0.08
//   phoneDrop    : phoneDropScore ≥ threshold AND phoneDropScore ≥ patientScore
//   uncertain    : neither
//
// Threshold comes from AppConstants.mlProbabilityThreshold (currently 0.50).
// ─────────────────────────────────────────────────────────────────────────────

class FallDetector {
  FallState _currentState = FallState.normal;
  DateTime? _stateStartTime;
  DateTime? _impactTime;

  // Large buffer: 300 samples × 20 ms = 6 seconds of context.
  final List<ImuData> _buffer = [];
  final int _bufferSize = 300;

  final GaitAnalyzer _gaitAnalyzer;

  FallDetector({required GaitAnalyzer gaitAnalyzer})
    : _gaitAnalyzer = gaitAnalyzer;

  final _fallEventController = StreamController<FallEvent>.broadcast();
  Stream<FallEvent> get fallEventStream => _fallEventController.stream;
  FallState get currentState => _currentState;

  // ── Public API ─────────────────────────────────────────────────────────────

  void processImuData(ImuData data) {
    _buffer.add(data);
    if (_buffer.length > _bufferSize) _buffer.removeAt(0);

    switch (_currentState) {
      case FallState.normal:
        _checkForFreeFallOrDirectImpact(data);
        break;
      case FallState.freeFall:
        _checkForImpact(data);
        break;
      case FallState.impact:
        _checkForStillness(data);
        break;
      case FallState.stillness:
        _confirmFall(data.timestamp);
        break;
      case FallState.confirmed:
        break;
    }
  }

  void reset() {
    _resetState();
    _buffer.clear();
  }

  void dispose() => _fallEventController.close();

  // ── State machine ──────────────────────────────────────────────────────────

  void _checkForFreeFallOrDirectImpact(ImuData data) {
    final accelG = data.accelerationMagnitude / AppConstants.gravity;
    final gyro = _gyroMag(data);
    final now = data.timestamp;

    // Primary path ── clean free-fall phase.
    if (accelG < AppConstants.fallFreeFallThreshold) {
      _stateStartTime ??= now;
      if (now.difference(_stateStartTime!).inMilliseconds >=
          AppConstants.fallFreeFallDurationMs) {
        _currentState = FallState.freeFall;
        _stateStartTime = now;
      }
      return;
    }

    _stateStartTime = null;

    // Direct-impact path ── bicep-mounted phone often skips free-fall.
    // Require body rotation (gyro > 1.0) to reduce false positives from
    // a phone being slammed on a table.
    if (accelG > AppConstants.fallImpactThreshold && gyro > 1.1) {
      _impactTime = now;
      _currentState = FallState.impact;
      _stateStartTime = now;
    }
  }

  void _checkForImpact(ImuData data) {
    final accelG = data.accelerationMagnitude / AppConstants.gravity;
    final now = data.timestamp;

    if (accelG > AppConstants.fallImpactThreshold) {
      _impactTime = now;
      _currentState = FallState.impact;
      _stateStartTime = now;
      return;
    }

    _stateStartTime ??= now;
    if (now.difference(_stateStartTime!).inMilliseconds > 1200) {
      _resetState(); // free-fall without follow-up impact — reject
    }
  }

  void _checkForStillness(ImuData data) {
    final accelG = data.accelerationMagnitude / AppConstants.gravity;
    final gyro = _gyroMag(data);
    final now = data.timestamp;

    final isNearGravity = accelG > 0.65 && accelG < 1.40;
    final isStill = gyro < 0.70;

    if (isNearGravity && isStill) {
      _stateStartTime ??= now;
      if (now.difference(_stateStartTime!).inMilliseconds >=
          AppConstants.fallStillnessDurationMs) {
        _currentState = FallState.stillness;
      }
      return;
    }

    // ← ADD THIS: movement detected — reset the stillness timer so
    // the 600ms must be CONSECUTIVE, not accumulated across gaps.
    _stateStartTime = null;

    // Hard timeout: if we never see stillness after the impact, bail out.
    final ref = _impactTime ?? now;
    if (now.difference(ref).inMilliseconds >
        AppConstants.fallStillnessDurationMs + 2000) {
      _resetState();
    }
  }

  void _confirmFall(DateTime now) {
    if (_buffer.length < 30) {
      _resetState();
      return;
    }

    // Use as much buffer as possible (up to 5 seconds back).
    final window = _buffer.sublist(max(0, _buffer.length - 250));
    final result = _classifyImpactWindow(window);

    if (result.label == FallClassification.patientFall &&
        result.confidence >= AppConstants.mlProbabilityThreshold) {
      _currentState = FallState.confirmed;

      developer.log(
        '[FALL_DETECTOR] ${result.label} '
        'p=${result.confidence.toStringAsFixed(2)} '
        '"${result.reason}"',
      );

      _fallEventController.add(
        FallEvent(
          timestamp: _impactTime ?? now,
          confidence: result.confidence,
          state: FallState.confirmed,
          classification: result.label,
          reason: result.reason,
        ),
      );

      Future.delayed(const Duration(seconds: 5), _resetState);
    } else {
      _resetState();
    }
  }

  // ── Classifier ─────────────────────────────────────────────────────────────

  _ClassificationResult _classifyImpactWindow(List<ImuData> window) {
    if (window.isEmpty) {
      return const _ClassificationResult(
        FallClassification.uncertainImpact,
        0,
        'Empty window',
      );
    }

    // 1) Find the peak and split into phases.
    int peakIndex = 0;
    double maxAccelG = 0;
    for (int i = 0; i < window.length; i++) {
      final g = window[i].accelerationMagnitude / AppConstants.gravity;
      if (g > maxAccelG) {
        maxAccelG = g;
        peakIndex = i;
      }
    }

    final preWindow =
        peakIndex > 0 ? window.sublist(0, peakIndex) : <ImuData>[];
    final postWindow =
        peakIndex < window.length - 1
            ? window.sublist(peakIndex + 1)
            : <ImuData>[];

    // 2) Whole-window statistics.
    double maxGyro = 0;
    double sumAccelG = 0;
    int lowGCount = 0;
    int lowGStreak = 0;
    int maxLowGStreak = 0;

    for (final d in window) {
      final g = d.accelerationMagnitude / AppConstants.gravity;
      final gyro = _gyroMag(d);
      if (gyro > maxGyro) maxGyro = gyro;
      sumAccelG += g;
      if (g < 0.55) {
        lowGCount++;
        lowGStreak++;
        if (lowGStreak > maxLowGStreak) {
          maxLowGStreak = lowGStreak;
        }
      } else {
        lowGStreak = 0;
      }
    }

    final meanAccelG = sumAccelG / window.length;
    double varAccel = 0;
    for (final d in window) {
      final g = d.accelerationMagnitude / AppConstants.gravity;
      varAccel += pow(g - meanAccelG, 2).toDouble();
    }
    varAccel /= window.length;

    final lowGRatio = lowGCount / window.length;

    // 3) Phase-aware feature scores.
    final stillnessScore = _postImpactStillnessScore(postWindow);
    final rotationScore = _fallRotationScore(preWindow);
    final preActivityScore = _preImpactActivityScore(preWindow);

    // 4) Gait context (bonus — works even without prior walking).
    final wasWalking =
        _gaitAnalyzer.cadence > 35 && _gaitAnalyzer.gaitStability > 0.35;

    // ── Patient score ─────────────────────────────────────────────────────
    // Maximum reachable without walking ≈ 0.22+0.05+0.30+0.22+0.12+0.04 = 0.95
    // Maximum reachable with walking    ≈ 1.13
    // Realistic fall (not perfect)      ≈ 0.55–0.75  → clears threshold of 0.50
    double patientScore = 0;

    if (maxAccelG >= 2.3) patientScore += 0.22;
    if (maxAccelG >= 3.0) patientScore += 0.05; // strong-impact bonus

    patientScore += stillnessScore * 0.30; // streak-based stillness
    patientScore += rotationScore * 0.22; // body arc vs tumble
    patientScore += preActivityScore * 0.12; // body was moving

    if (wasWalking) patientScore += 0.18; // gait context bonus
    if (varAccel > 0.25) patientScore += 0.03;
    if (maxGyro > 1.2) patientScore += 0.01;

    // ── Phone-drop score ──────────────────────────────────────────────────
    // Max ≈ 0.25+0.10+0.28+0.28+0.22 = 1.13  (minus walking penalty)
    // Realistic phone drop ≈ 0.50–0.80
    double phoneDropScore = 0;

    // Long free-fall = dropped from height.
    if (lowGRatio > 0.12) phoneDropScore += 0.25;
    if (lowGRatio > 0.22) phoneDropScore += 0.10;
    if (maxLowGStreak >= 8) phoneDropScore += 0.25;

    // Hard impact with no body movement before it = desk/pocket drop.
    if (maxAccelG >= 2.8 && preActivityScore < 0.20) phoneDropScore += 0.30;

    // Chaotic pre-impact rotation = phone tumbling.
    if (rotationScore < 0) phoneDropScore += 0.28;

    // Became still with no prior body motion = rested on a surface.
    if (stillnessScore > 0.6 &&
        rotationScore < 0.35 &&
        preActivityScore < 0.30) {
      phoneDropScore += 0.22;
    }

    // If the person was walking, a phone drop is very unlikely.
    if (wasWalking) phoneDropScore -= 0.25;

    // ── Decision ──────────────────────────────────────────────────────────
    final threshold = AppConstants.mlProbabilityThreshold;

    if (maxAccelG > 3.0 && lowGRatio > 0.14 && rotationScore < 0.10) {
      return _ClassificationResult(
        FallClassification.phoneDrop,
        min(max(phoneDropScore, 0.75), 0.99),
        'Rejected: high-impact low-G drop pattern',
      );
    }

    if (maxAccelG >= 2.8 && maxLowGStreak >= 8 && rotationScore < 0.55) {
      return _ClassificationResult(
        FallClassification.phoneDrop,
        min(max(phoneDropScore, 0.75), 0.99),
        'Rejected: consecutive low-G phone-drop streak',
      );
    }

    if (!wasWalking &&
        maxAccelG >= 2.8 &&
        preActivityScore < 0.15 &&
        rotationScore < 0.25 &&
        stillnessScore > 0.60) {
      return _ClassificationResult(
        FallClassification.phoneDrop,
        min(max(phoneDropScore, 0.65), 0.99),
        'Rejected: direct impact without patient motion',
      );
    }

    if (patientScore >= threshold && patientScore >= phoneDropScore + 0.12) {
      return _ClassificationResult(
        FallClassification.patientFall,
        min(patientScore, 0.99),
        'Impact(${maxAccelG.toStringAsFixed(1)}g) + rotation + stillness'
        '${wasWalking ? " + gait" : ""}',
      );
    }

    if (phoneDropScore >= threshold && phoneDropScore >= patientScore) {
      return _ClassificationResult(
        FallClassification.phoneDrop,
        min(phoneDropScore, 0.99),
        'Rejected: phone drop pattern '
        '(lowG=${lowGRatio.toStringAsFixed(2)}, '
        'rotation=${rotationScore.toStringAsFixed(2)})',
      );
    }

    return _ClassificationResult(
      FallClassification.uncertainImpact,
      max(patientScore, phoneDropScore),
      'Uncertain — patient=${patientScore.toStringAsFixed(2)} '
      'drop=${phoneDropScore.toStringAsFixed(2)}',
    );
  }

  // ── Feature helpers ────────────────────────────────────────────────────────

  /// Longest *consecutive* run of still samples post-impact.
  /// Distinguishes a body at rest from a phone bouncing after a drop.
  double _postImpactStillnessScore(List<ImuData> post) {
    if (post.isEmpty) return 0;

    int streak = 0, maxStreak = 0;
    for (final d in post) {
      final g = d.accelerationMagnitude / AppConstants.gravity;
      final gyro = _gyroMag(d);
      // Near 1 g and gyro quiet = body lying on floor.
      if (g > 0.65 && g < 1.40 && gyro < 0.70) {
        streak++;
        if (streak > maxStreak) maxStreak = streak;
      } else {
        streak = 0;
      }
    }

    // At 50 Hz: 8 samples ≈ 160 ms, 15 ≈ 300 ms, 25 ≈ 500 ms.
    if (maxStreak >= 25) return 1.00;
    if (maxStreak >= 15) return 0.75;
    if (maxStreak >= 8) return 0.40;
    if (maxStreak >= 4) return 0.15;
    return 0;
  }

  /// +ve = sustained directional arc (body falling).
  /// −ve = chaotic tumbling (phone dropped/thrown).
  double _fallRotationScore(List<ImuData> pre) {
    if (pre.length < 4) return 0;

    final gyros = pre.map(_gyroMag).toList();
    final mean = gyros.reduce((a, b) => a + b) / gyros.length;

    double variance = 0;
    for (final g in gyros) {
      variance += pow(g - mean, 2).toDouble();
    }
    variance /= gyros.length;
    final stdDev = sqrt(variance);

    // Chaotic tumble: high variance AND significant mean rotation.
    if (stdDev > 2.2 && mean > 0.8) return -0.50;
    if (stdDev > 1.8 && mean > 1.0) return -0.25;

    // Smooth body arc: meaningful rotation, low spread.
    if (mean > 1.8 && stdDev < 1.0) return 1.00;
    if (mean > 1.2 && stdDev < 1.4) return 0.65;
    if (mean > 0.7 && stdDev < 1.8) return 0.35;
    if (mean > 0.4) return 0.15;
    return 0;
  }

  /// Ratio of samples with body-like movement before impact.
  /// High when a person was moving/walking; near-zero for a phone on a desk.
  double _preImpactActivityScore(List<ImuData> pre) {
    if (pre.isEmpty) return 0;

    int active = 0;
    for (final d in pre) {
      final g = d.accelerationMagnitude / AppConstants.gravity;
      final gyro = _gyroMag(d);
      final isLowGTumble = g < 0.70 && gyro > 0.80;
      final isBodyLikeAcceleration = g >= 0.75 && g <= 1.85;
      final isBodyLikeRotation = gyro > 0.35 && gyro < 2.60;

      // Body-like: arm swinging, weight shifting, stumbling. A low-G sample
      // with fast rotation is usually a tumbling phone, not patient movement.
      if (!isLowGTumble && isBodyLikeAcceleration && isBodyLikeRotation) {
        active++;
      }
    }

    final ratio = active / pre.length;
    if (ratio > 0.60) return 1.00;
    if (ratio > 0.40) return 0.65;
    if (ratio > 0.20) return 0.35;
    if (ratio > 0.08) return 0.10;
    return 0;
  }

  double _gyroMag(ImuData d) => sqrt(
    d.gyroscopeX * d.gyroscopeX +
        d.gyroscopeY * d.gyroscopeY +
        d.gyroscopeZ * d.gyroscopeZ,
  );

  // ── Internal helpers ───────────────────────────────────────────────────────

  void _resetState() {
    _currentState = FallState.normal;
    _stateStartTime = null;
    _impactTime = null;
  }
}

// ── Data classes ───────────────────────────────────────────────────────────

class _ClassificationResult {
  final FallClassification label;
  final double confidence;
  final String reason;
  const _ClassificationResult(this.label, this.confidence, this.reason);
}

class FallEvent {
  final DateTime timestamp;
  final double confidence;
  final FallState state;
  final FallClassification classification;
  final String reason;

  FallEvent({
    required this.timestamp,
    required this.confidence,
    required this.state,
    this.classification = FallClassification.patientFall,
    this.reason = '',
  });
}
