import 'package:equatable/equatable.dart';
import '../../../../core/constants/sensor_data.dart';
import '../../../../core/utils/fall_detector.dart';

enum FallDetectionStatus { initial, monitoring, fallDetected, error }

class FallDetectionState extends Equatable {
  final FallDetectionStatus status;
  final ImuData? latestImuData;
  final FallEvent? lastFallEvent;
  final int stepCount;
  final double cadence;
  final double gaitStability;
  final bool isAccelerometerAvailable;
  final bool isGyroscopeAvailable;
  final String? errorMessage;

  const FallDetectionState({
    this.status = FallDetectionStatus.initial,
    this.latestImuData,
    this.lastFallEvent,
    this.stepCount = 0,
    this.cadence = 0,
    this.gaitStability = 1.0,
    this.isAccelerometerAvailable = false,
    this.isGyroscopeAvailable = false,
    this.errorMessage,
  });

  FallDetectionState copyWith({
    FallDetectionStatus? status,
    ImuData? latestImuData,
    FallEvent? lastFallEvent,
    int? stepCount,
    double? cadence,
    double? gaitStability,
    bool? isAccelerometerAvailable,
    bool? isGyroscopeAvailable,
    String? errorMessage,
  }) {
    return FallDetectionState(
      status: status ?? this.status,
      latestImuData: latestImuData ?? this.latestImuData,
      lastFallEvent: lastFallEvent ?? this.lastFallEvent,
      stepCount: stepCount ?? this.stepCount,
      cadence: cadence ?? this.cadence,
      gaitStability: gaitStability ?? this.gaitStability,
      isAccelerometerAvailable:
          isAccelerometerAvailable ?? this.isAccelerometerAvailable,
      isGyroscopeAvailable: isGyroscopeAvailable ?? this.isGyroscopeAvailable,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    latestImuData,
    lastFallEvent,
    stepCount,
    cadence,
    gaitStability,
    isAccelerometerAvailable,
    isGyroscopeAvailable,
    errorMessage,
  ];
}
