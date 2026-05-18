import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../../features/fall_detection/presentation/bloc/fall_detection_bloc.dart';
import '../../../../features/fall_detection/presentation/bloc/fall_detection_state.dart';
import '../../../../features/fall_detection/presentation/bloc/fall_detection_event.dart';
import '../../../../shared/theme/app_theme.dart';

class GaitReportScreen extends StatelessWidget {
  final FallDetectionBloc bloc;

  const GaitReportScreen({super.key, required this.bloc});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundDark,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundDark,
        title: const Text('Gait Report'),
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: AppTheme.textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppTheme.textSecondary,
            ),
            onPressed: () => bloc.add(ResetFallDetectionEvent()),
            tooltip: 'Reset',
          ),
        ],
      ),
      body: BlocBuilder<FallDetectionBloc, FallDetectionState>(
        bloc: bloc,
        builder: (context, state) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SummaryCard(state: state),
                const SizedBox(height: 14),
                _StabilityCard(state: state),
                const SizedBox(height: 14),
                _RecommendationsCard(state: state),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Summary ────────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final FallDetectionState state;
  const _SummaryCard({required this.state});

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
                  color: AppTheme.primaryColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.analytics_rounded,
                  color: AppTheme.primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Session Summary', style: AppTheme.titleMedium),
                  Text(
                    'Current monitoring session',
                    style: AppTheme.bodyMedium,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _StatBox(
                  label: 'TOTAL STEPS',
                  value: state.stepCount.toString(),
                  icon: Icons.directions_walk_rounded,
                  color: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatBox(
                  label: 'CADENCE',
                  value: state.cadence.toStringAsFixed(1),
                  unit: '/min',
                  icon: Icons.speed_rounded,
                  color: AppTheme.accentTeal,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;
  final IconData icon;
  final Color color;

  const _StatBox({
    required this.label,
    required this.value,
    this.unit,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  if (unit != null)
                    TextSpan(
                      text: unit,
                      style: TextStyle(
                        fontSize: 13,
                        color: color.withValues(alpha: 0.7),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: AppTheme.caption),
        ],
      ),
    );
  }
}

// ── Stability ──────────────────────────────────────────────────────────────

class _StabilityCard extends StatelessWidget {
  final FallDetectionState state;
  const _StabilityCard({required this.state});

  Color _color(double s) {
    if (s > 0.7) return AppTheme.secondaryColor;
    if (s > 0.4) return AppTheme.accentOrange;
    return AppTheme.errorColor;
  }

  String _label(double s) {
    if (s > 0.7) return 'Excellent';
    if (s > 0.4) return 'Moderate';
    return 'Low';
  }

  @override
  Widget build(BuildContext context) {
    final s = state.gaitStability;
    final color = _color(s);
    final pct = (s * 100).toStringAsFixed(0);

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
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.balance_rounded, color: color, size: 20),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Gait Stability', style: AppTheme.titleMedium),
                  Text('Step regularity score', style: AppTheme.bodyMedium),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              // Pie chart
              LayoutBuilder(
                builder: (context, constraints) {
                  const size = 120.0;
                  return SizedBox(
                    width: size,
                    height: size,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieChart(
                          PieChartData(
                            sectionsSpace: 0,
                            centerSpaceRadius: 44,
                            sections: [
                              PieChartSectionData(
                                value: s * 100,
                                color: color,
                                title: '',
                                radius: 16,
                              ),
                              PieChartSectionData(
                                value: (1 - s) * 100,
                                color: color.withValues(alpha: 0.12),
                                title: '',
                                radius: 16,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$pct%',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppBadge(
                      label: _label(s).toUpperCase(),
                      color: color,
                      fontSize: 11,
                    ),
                    const SizedBox(height: 10),
                    Text(_message(s), style: AppTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _message(double s) {
    if (s > 0.7) {
      return 'Your gait is consistent and well-controlled. Keep it up!';
    }
    if (s > 0.4) {
      return 'Moderate regularity. Balance exercises may help improve this score.';
    }
    return 'High variability detected. Consider consulting a physiotherapist.';
  }
}

// ── Recommendations ────────────────────────────────────────────────────────

class _RecommendationsCard extends StatelessWidget {
  final FallDetectionState state;
  const _RecommendationsCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final recs = <_Rec>[];

    if (state.stepCount < 100) {
      recs.add(
        const _Rec(
          icon: Icons.directions_walk_rounded,
          color: AppTheme.accentTeal,
          title: 'Increase daily activity',
          body: 'Try to walk more throughout the day.',
        ),
      );
    }
    if (state.gaitStability < 0.5) {
      recs.add(
        const _Rec(
          icon: Icons.fitness_center_rounded,
          color: AppTheme.accentOrange,
          title: 'Balance exercises',
          body: 'Regular balance training can improve your stability score.',
        ),
      );
    }
    if (state.cadence < 50) {
      recs.add(
        const _Rec(
          icon: Icons.speed_rounded,
          color: AppTheme.primaryColor,
          title: 'Gradual pace increase',
          body:
              'Gradually increase your walking speed for better cardiovascular health.',
        ),
      );
    }

    if (recs.isEmpty) {
      recs.add(
        const _Rec(
          icon: Icons.star_rounded,
          color: AppTheme.secondaryColor,
          title: 'Great work!',
          body: 'All metrics look healthy. Keep up your routine.',
        ),
      );
      recs.add(
        const _Rec(
          icon: Icons.monitor_heart_rounded,
          color: AppTheme.accentTeal,
          title: 'Stay consistent',
          body: 'Regular monitoring helps maintain good mobility over time.',
        ),
      );
    }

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
                  color: AppTheme.accentPurple.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.lightbulb_outline_rounded,
                  color: AppTheme.accentPurple,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Text('Recommendations', style: AppTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 16),
          ...recs.map((r) => _RecTile(rec: r)),
        ],
      ),
    );
  }
}

class _Rec {
  final IconData icon;
  final Color color;
  final String title;
  final String body;
  const _Rec({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });
}

class _RecTile extends StatelessWidget {
  final _Rec rec;
  const _RecTile({required this.rec});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: rec.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(rec.icon, color: rec.color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rec.title,
                  style: AppTheme.bodyLarge.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(rec.body, style: AppTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
