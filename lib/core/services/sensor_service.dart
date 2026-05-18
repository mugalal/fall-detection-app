import 'dart:async';
import 'package:sensors_plus/sensors_plus.dart';
import '../constants/app_constants.dart';
import '../constants/sensor_data.dart';

class SensorService {
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  StreamSubscription<GyroscopeEvent>? _gyroscopeSubscription;

  final _imuController = StreamController<ImuData>.broadcast();

  bool _isAccelerometerAvailable = false;
  bool _isGyroscopeAvailable = false;
  bool _isMonitoring = false;

  AccelerometerEvent? _lastAccel;
  GyroscopeEvent? _lastGyro;

  final _availabilityController = StreamController<bool>.broadcast();
  Stream<bool> get availabilityStream => _availabilityController.stream;

  bool get isAccelerometerAvailable => _isAccelerometerAvailable;
  bool get isGyroscopeAvailable => _isGyroscopeAvailable;
  bool get isMonitoring => _isMonitoring;

  Stream<ImuData> get imuStream => _imuController.stream;

  Future<void> checkSensorAvailability() async {
    try {
      _accelerometerSubscription = accelerometerEventStream(
        samplingPeriod: Duration(milliseconds: AppConstants.sensorSampleRateMs),
      ).listen(
        (event) {
          _isAccelerometerAvailable = true;
          _lastAccel = event;
          _combineAndEmit();
        },
        onError: (error) {
          _isAccelerometerAvailable = false;
        },
        cancelOnError: false,
      );
    } catch (e) {
      _isAccelerometerAvailable = false;
    }

    try {
      _gyroscopeSubscription = gyroscopeEventStream(
        samplingPeriod: Duration(milliseconds: AppConstants.sensorSampleRateMs),
      ).listen(
        (event) {
          _isGyroscopeAvailable = true;
          _lastGyro = event;
          _combineAndEmit();
        },
        onError: (error) {
          _isGyroscopeAvailable = false;
        },
        cancelOnError: false,
      );
    } catch (e) {
      _isGyroscopeAvailable = false;
    }

    await Future.delayed(const Duration(milliseconds: 100));
    _availabilityController.add(_isAccelerometerAvailable);
  }

  void _combineAndEmit() {
    if (_lastAccel != null && _lastGyro != null) {
      final imuData = ImuData.fromAccelAndGyro(
        accelX: _lastAccel!.x,
        accelY: _lastAccel!.y,
        accelZ: _lastAccel!.z,
        gyroX: _lastGyro!.x,
        gyroY: _lastGyro!.y,
        gyroZ: _lastGyro!.z,
      );
      _imuController.add(imuData);
    } else if (_lastAccel != null && _lastGyro == null) {
      final imuData = ImuData.fromAccelAndGyro(
        accelX: _lastAccel!.x,
        accelY: _lastAccel!.y,
        accelZ: _lastAccel!.z,
        gyroX: 0,
        gyroY: 0,
        gyroZ: 0,
      );
      _imuController.add(imuData);
    }
  }

  Future<void> startMonitoring() async {
    if (_isMonitoring) return;

    _isMonitoring = true;
    await checkSensorAvailability();
  }

  Future<void> stopMonitoring() async {
    _isMonitoring = false;

    await _accelerometerSubscription?.cancel();
    await _gyroscopeSubscription?.cancel();

    _accelerometerSubscription = null;
    _gyroscopeSubscription = null;
    _lastAccel = null;
    _lastGyro = null;
  }

  Future<void> dispose() async {
    await stopMonitoring();
    await _imuController.close();
    await _availabilityController.close();
  }
}
