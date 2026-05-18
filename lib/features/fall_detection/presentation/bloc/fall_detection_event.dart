import 'package:equatable/equatable.dart';
import '../../../../core/constants/sensor_data.dart';
import '../../../../core/utils/fall_detector.dart';

abstract class FallDetectionEvent extends Equatable {
  const FallDetectionEvent();

  @override
  List<Object?> get props => [];
}

class StartMonitoringEvent extends FallDetectionEvent {}

class StopMonitoringEvent extends FallDetectionEvent {}

class ImuDataReceivedEvent extends FallDetectionEvent {
  final ImuData imuData;

  const ImuDataReceivedEvent(this.imuData);

  @override
  List<Object?> get props => [imuData];
}

class FallDetectedEvent extends FallDetectionEvent {
  final FallEvent fallEvent;

  const FallDetectedEvent(this.fallEvent);

  @override
  List<Object?> get props => [fallEvent];
}

class DismissFallAlertEvent extends FallDetectionEvent {}

class ResetFallDetectionEvent extends FallDetectionEvent {}

/// Dispatched by the Simulate-Fall flow. Flips the UI into the
/// `fallDetected` state without re-writing Firestore or re-triggering
/// the alert pipeline (those already ran in _simulateFall).
class SimulatedFallEvent extends FallDetectionEvent {
  final double confidence;
  const SimulatedFallEvent({this.confidence = 0.92});

  @override
  List<Object?> get props => [confidence];
}

class UpdateGaitDataEvent extends FallDetectionEvent {
  final ImuData imuData;

  const UpdateGaitDataEvent(this.imuData);

  @override
  List<Object?> get props => [imuData];
}
