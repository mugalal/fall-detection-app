import 'dart:math' as math;
import 'package:equatable/equatable.dart';

class ImuData extends Equatable {
  final double accelerationX;
  final double accelerationY;
  final double accelerationZ;
  final double gyroscopeX;
  final double gyroscopeY;
  final double gyroscopeZ;

  /// True Euclidean magnitude: √(x²+y²+z²) in m/s².
  /// The old implementation stored x²+y²+z² (squared) and then took √ in the
  /// getter, so the getter accidentally returned the right value — but any code
  /// reading `.magnitude` directly got a wildly inflated squared value.
  /// Both fields are now identical and correct.
  final double magnitude;
  final DateTime timestamp;

  const ImuData({
    required this.accelerationX,
    required this.accelerationY,
    required this.accelerationZ,
    required this.gyroscopeX,
    required this.gyroscopeY,
    required this.gyroscopeZ,
    required this.magnitude,
    required this.timestamp,
  });

  factory ImuData.fromAccelAndGyro({
    required double accelX,
    required double accelY,
    required double accelZ,
    required double gyroX,
    required double gyroY,
    required double gyroZ,
  }) {
    final mag = math.sqrt(accelX * accelX + accelY * accelY + accelZ * accelZ);
    return ImuData(
      accelerationX: accelX,
      accelerationY: accelY,
      accelerationZ: accelZ,
      gyroscopeX: gyroX,
      gyroscopeY: gyroY,
      gyroscopeZ: gyroZ,
      magnitude: mag,
      timestamp: DateTime.now(),
    );
  }

  /// Same as [magnitude] — kept for compatibility with existing call-sites.
  double get accelerationMagnitude => magnitude;

  @override
  List<Object?> get props => [
    accelerationX,
    accelerationY,
    accelerationZ,
    gyroscopeX,
    gyroscopeY,
    gyroscopeZ,
    magnitude,
    timestamp,
  ];
}

class SensorDataBuffer {
  final List<ImuData> data;
  final int maxSize;

  SensorDataBuffer({this.maxSize = 250}) : data = [];

  void add(ImuData imuData) {
    data.add(imuData);
    if (data.length > maxSize) data.removeAt(0);
  }

  void clear() => data.clear();

  bool get isEmpty => data.isEmpty;
  bool get isNotEmpty => data.isNotEmpty;
  int get length => data.length;
  ImuData? get last => data.isNotEmpty ? data.last : null;

  List<ImuData> get window {
    final cutoff = DateTime.now().subtract(const Duration(milliseconds: 3000));
    return data.where((d) => d.timestamp.isAfter(cutoff)).toList();
  }

  List<ImuData> get lastN {
    if (data.length <= maxSize) return List.from(data);
    return data.sublist(data.length - maxSize);
  }
}
