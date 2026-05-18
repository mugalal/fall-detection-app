import 'package:flutter/material.dart';
import '../../../../core/services/caregiver_service.dart';
import '../../../../shared/models/fall_event_model.dart';
import '../../../../shared/theme/app_theme.dart';

class FallHistoryList extends StatelessWidget {
  final String patientId;
  final CaregiverService caregiverService;

  const FallHistoryList({
    super.key,
    required this.patientId,
    required this.caregiverService,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<FallEventModel>>(
      stream: caregiverService.getPatientFallEvents(patientId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.primaryColor),
          );
        }

        final events = snapshot.data ?? [];

        if (events.isEmpty) {
          return Container(
            decoration: AppTheme.cardDecoration(),
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.secondaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppTheme.secondaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Text('No fall events recorded', style: AppTheme.bodyMedium),
              ],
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
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.errorColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.history_rounded,
                      color: AppTheme.errorColor,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('Fall History', style: AppTheme.titleMedium),
                  const Spacer(),
                  AppBadge(
                    label:
                        '${events.length} event${events.length != 1 ? 's' : ''}',
                    color: AppTheme.primaryColor,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...events.take(5).map((e) => _FallEventTile(event: e)),
            ],
          ),
        );
      },
    );
  }
}

class _FallEventTile extends StatelessWidget {
  final FallEventModel event;
  const _FallEventTile({required this.event});

  @override
  Widget build(BuildContext context) {
    final isDismissed = event.isDismissed;
    final severityColor =
        event.severity == 'high'
            ? AppTheme.errorColor
            : event.severity == 'medium'
            ? AppTheme.accentOrange
            : AppTheme.secondaryColor;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                isDismissed
                    ? Colors.white.withValues(alpha: 0.05)
                    : severityColor.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (isDismissed ? AppTheme.secondaryColor : severityColor)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isDismissed
                    ? Icons.check_circle_rounded
                    : Icons.warning_amber_rounded,
                color: isDismissed ? AppTheme.secondaryColor : severityColor,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fall at ${event.timeString}',
                    style: AppTheme.bodyLarge.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(event.dateString, style: AppTheme.caption),
                      if (event.location != null) ...[
                        Text(' · ', style: AppTheme.caption),
                        Icon(
                          Icons.location_on_outlined,
                          size: 10,
                          color: AppTheme.textMuted,
                        ),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(
                            event.location!,
                            style: AppTheme.caption,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Badges column
            IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  AppBadge(
                    label: event.severity.toUpperCase(),
                    color: severityColor,
                  ),
                  if (event.isSimulated) ...[
                    const SizedBox(height: 4),
                    AppBadge(label: 'SIM', color: AppTheme.accentOrange),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
