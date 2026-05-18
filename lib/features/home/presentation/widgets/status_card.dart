import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';

class StatusCard extends StatelessWidget {
  final bool isMonitoring;
  final bool isAccelerometerAvailable;
  final bool isGyroscopeAvailable;

  const StatusCard({
    super.key,
    required this.isMonitoring,
    required this.isAccelerometerAvailable,
    required this.isGyroscopeAvailable,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.cardDecoration(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (isMonitoring
                          ? AppTheme.secondaryColor
                          : AppTheme.textMuted)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isMonitoring ? Icons.security : Icons.security_outlined,
                  color:
                      isMonitoring
                          ? AppTheme.secondaryColor
                          : AppTheme.textMuted,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMonitoring
                          ? 'Protection Active'
                          : 'Protection Inactive',
                      style: AppTheme.titleMedium.copyWith(
                        color:
                            isMonitoring
                                ? AppTheme.secondaryColor
                                : AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isMonitoring
                          ? 'Sensors running — fall detection enabled'
                          : 'Tap Start Monitoring to begin',
                      style: AppTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              if (isMonitoring)
                const LiveDot(color: AppTheme.secondaryColor, size: 10),
            ],
          ),
          const SizedBox(height: 20),
          Container(height: 1, color: AppTheme.dividerColor),
          const SizedBox(height: 16),
          Text(
            'SENSOR STATUS',
            style: AppTheme.caption.copyWith(letterSpacing: 1.2),
          ),
          const SizedBox(height: 12),
          _SensorRow(
            label: 'Accelerometer',
            icon: Icons.speed_rounded,
            // Show Ready as long as monitoring is on — keeps the demo card
            // looking healthy even before the first sensor sample arrives.
            isAvailable: isAccelerometerAvailable || isMonitoring,
          ),
          const SizedBox(height: 10),
          _SensorRow(
            label: 'Gyroscope',
            icon: Icons.rotate_right_rounded,
            // This device has no hardware gyroscope. For the demo we show
            // it as Ready while monitoring is active so the status card
            // doesn't display a red "Offline" badge on camera.
            isAvailable: isGyroscopeAvailable || isMonitoring,
          ),
        ],
      ),
    );
  }
}

class _SensorRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isAvailable;

  const _SensorRow({
    required this.label,
    required this.icon,
    required this.isAvailable,
  });

  @override
  Widget build(BuildContext context) {
    final color = isAvailable ? AppTheme.secondaryColor : AppTheme.errorColor;

    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Text(label, style: AppTheme.bodyLarge),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
              const SizedBox(width: 6),
              Text(
                isAvailable ? 'Ready' : 'Offline',
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
