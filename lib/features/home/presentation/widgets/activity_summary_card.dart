import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';

class ActivitySummaryCard extends StatelessWidget {
  final int stepCount;
  final double cadence;
  final double gaitStability;

  const ActivitySummaryCard({
    super.key,
    required this.stepCount,
    required this.cadence,
    required this.gaitStability,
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
                  color: AppTheme.accentTeal.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.directions_walk_rounded,
                  color: AppTheme.accentTeal,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Activity Summary', style: AppTheme.titleMedium),
                  Text('Current session', style: AppTheme.bodyMedium),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'STEPS',
                  value: stepCount.toString(),
                  icon: Icons.directions_walk_rounded,
                  color: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricTile(
                  label: 'CADENCE',
                  value: cadence.toStringAsFixed(1),
                  unit: '/min',
                  icon: Icons.timer_rounded,
                  color: AppTheme.accentTeal,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricTile(
                  label: 'STABILITY',
                  value: (gaitStability * 100).toStringAsFixed(0),
                  unit: '%',
                  icon: Icons.balance_rounded,
                  color: _stabilityColor(gaitStability),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _stabilityColor(double s) {
    if (s > 0.7) return AppTheme.secondaryColor;
    if (s > 0.4) return AppTheme.accentOrange;
    return AppTheme.errorColor;
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;
  final IconData icon;
  final Color color;

  const _MetricTile({
    required this.label,
    required this.value,
    this.unit,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  if (unit != null)
                    TextSpan(
                      text: unit,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: color.withValues(alpha: 0.7),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: AppTheme.caption, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
