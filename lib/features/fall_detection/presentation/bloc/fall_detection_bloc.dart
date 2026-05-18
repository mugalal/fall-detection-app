import 'dart:developer';
import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/constants/sensor_data.dart';
import '../../../../core/services/sensor_service.dart';
import '../../../../core/utils/fall_detector.dart';
import '../../../../core/utils/gait_analyzer.dart';
import '../../../../core/services/alert_service.dart';
import 'fall_detection_event.dart';
import 'fall_detection_state.dart';

class FallDetectionBloc extends Bloc<FallDetectionEvent, FallDetectionState> {
  final SensorService _sensorService;
  final FallDetector _fallDetector;
  final GaitAnalyzer _gaitAnalyzer;
  final AlertService _alertService;
  final String _patientId;
  String _patientName;

  StreamSubscription<ImuData>? _imuSubscription;
  StreamSubscription<FallEvent>? _fallSubscription;

  FallDetectionBloc({
    required SensorService sensorService,
    required FallDetector fallDetector,
    required GaitAnalyzer gaitAnalyzer,
    required AlertService alertService,
    required String patientId,
    String patientName = 'Patient',
  }) : _sensorService = sensorService,
       _fallDetector = fallDetector,
       _gaitAnalyzer = gaitAnalyzer,
       _alertService = alertService,
       _patientId = patientId,
       _patientName = patientName,
       super(const FallDetectionState()) {
    on<StartMonitoringEvent>(_onStartMonitoring);
    on<StopMonitoringEvent>(_onStopMonitoring);
    on<ImuDataReceivedEvent>(_onImuDataReceived);
    on<FallDetectedEvent>(_onFallDetected);
    on<DismissFallAlertEvent>(_onDismissFallAlert);
    on<ResetFallDetectionEvent>(_onReset);
    on<SimulatedFallEvent>(_onSimulatedFall);
  }

  void _onSimulatedFall(
    SimulatedFallEvent event,
    Emitter<FallDetectionState> emit,
  ) {
    final fakeEvent = FallEvent(
      timestamp: DateTime.now(),
      confidence: event.confidence,
      state: FallState.confirmed,
      classification: FallClassification.patientFall,
      reason: 'Simulated for demo',
    );
    emit(
      state.copyWith(
        status: FallDetectionStatus.fallDetected,
        lastFallEvent: fakeEvent,
      ),
    );
  }

  Future<void> _onStartMonitoring(
    StartMonitoringEvent event,
    Emitter<FallDetectionState> emit,
  ) async {
    try {
      await _imuSubscription?.cancel();
      await _fallSubscription?.cancel();

      _imuSubscription = _sensorService.imuStream.listen((imuData) {
        add(ImuDataReceivedEvent(imuData));
      });

      _fallSubscription = _fallDetector.fallEventStream.listen((fallEvent) {
        add(FallDetectedEvent(fallEvent));
      });

      await _sensorService.startMonitoring();

      emit(
        state.copyWith(
          status: FallDetectionStatus.monitoring,
          isAccelerometerAvailable: _sensorService.isAccelerometerAvailable,
          isGyroscopeAvailable: _sensorService.isGyroscopeAvailable,
          errorMessage: null,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: FallDetectionStatus.error,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  Future<void> _onStopMonitoring(
    StopMonitoringEvent event,
    Emitter<FallDetectionState> emit,
  ) async {
    await _imuSubscription?.cancel();
    await _fallSubscription?.cancel();

    _imuSubscription = null;
    _fallSubscription = null;

    await _sensorService.stopMonitoring();

    _fallDetector.reset();
    _gaitAnalyzer.reset();

    emit(state.copyWith(status: FallDetectionStatus.initial));
  }

  void _onImuDataReceived(
    ImuDataReceivedEvent event,
    Emitter<FallDetectionState> emit,
  ) {
    _gaitAnalyzer.processImuData(event.imuData);
    _fallDetector.processImuData(event.imuData);

    emit(
      state.copyWith(
        latestImuData: event.imuData,
        stepCount: _gaitAnalyzer.stepCount,
        cadence: _gaitAnalyzer.cadence,
        gaitStability: _gaitAnalyzer.gaitStability,
      ),
    );
  }

  void updatePatientName(String name) {
    _patientName = name;
    log('[FALL_BLOC] Patient name updated: $name');
  }

  Future<void> _onFallDetected(
    FallDetectedEvent event,
    Emitter<FallDetectionState> emit,
  ) async {
    log('[FALL_BLOC] Fall detected! Confidence: ${event.fallEvent.confidence}');
    log(
      '[FALL_BLOC] Sending alert for patientId=$_patientId, name=$_patientName',
    );

    try {
      final eventId = const Uuid().v4();

      await FirebaseFirestore.instance
          .collection('fall_events')
          .doc(eventId)
          .set({
            'patientId': _patientId,
            'patientName': _patientName.isNotEmpty ? _patientName : 'Patient',
            'timestamp': Timestamp.fromDate(DateTime.now()),
            'severity': event.fallEvent.confidence >= 0.85 ? 'high' : 'medium',
            'notificationSent': true,
            'isSimulated': false,
            'confidence': event.fallEvent.confidence,
          });

      log('[FALL_BLOC] Real fall event written to Firestore');
    } catch (e) {
      log('[FALL_BLOC] Failed to write real fall event: $e');
    }

    await _alertService.triggerFallAlert(
      patientId: _patientId,
      patientName: _patientName,
    );

    log('[FALL_BLOC] Alert pipeline complete');

    emit(
      state.copyWith(
        status: FallDetectionStatus.fallDetected,
        lastFallEvent: event.fallEvent,
      ),
    );
  }

  Future<void> _onDismissFallAlert(
    DismissFallAlertEvent event,
    Emitter<FallDetectionState> emit,
  ) async {
    await _alertService.cancelAlert();

    emit(state.copyWith(status: FallDetectionStatus.monitoring));
  }

  void _onReset(
    ResetFallDetectionEvent event,
    Emitter<FallDetectionState> emit,
  ) {
    _fallDetector.reset();
    _gaitAnalyzer.reset();

    emit(
      state.copyWith(
        status: FallDetectionStatus.monitoring,
        stepCount: 0,
        cadence: 0,
        gaitStability: 1.0,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _imuSubscription?.cancel();
    await _fallSubscription?.cancel();

    await _sensorService.dispose();
    _fallDetector.dispose();

    return super.close();
  }
}
