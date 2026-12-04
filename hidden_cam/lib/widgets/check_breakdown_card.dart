import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../models/check_execution_result.dart';
import 'rounded_card.dart';

class CheckBreakdownCard extends StatelessWidget {
  final List<CheckExecutionResult> checkResults;

  const CheckBreakdownCard({
    super.key,
    required this.checkResults,
  });

  @override
  Widget build(BuildContext context) {
    if (checkResults.isEmpty) {
      return const SizedBox.shrink();
    }

    final allDevices =
        checkResults.expand((c) => c.discoveredDevices).toList();

    return RoundedCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.fact_check_outlined,
                size: 18,
                color: AppColors.naturalTeal,
              ),
              SizedBox(width: 8),
              Text(
                'Check Breakdown',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.deepForestGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(checkResults.length, (idx) {
            final item = checkResults[idx];
            return Padding(
              padding: EdgeInsets.only(
                bottom: idx == checkResults.length - 1 ? 0 : 10,
              ),
              child: _CheckResultTile(item: item),
            );
          }),
          if (allDevices.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.outlineLight),
            const SizedBox(height: 10),
            Text(
              'Discovered Local & Nearby Devices (${allDevices.length})',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.deepForestGreen,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Ordinary routers, smart TVs, printers, and phones appear here and are not evidence of a hidden camera.',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textTertiary,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            ...allDevices.take(8).map(
                  (d) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            d.isStreamingService
                                ? Icons.videocam_outlined
                                : Icons.devices_other_rounded,
                            size: 16,
                            color: d.isStreamingService
                                ? AppColors.softAmber
                                : AppColors.naturalTeal,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  d.name,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.deepForestGreen,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${d.category}${d.address.isNotEmpty ? ' · ${d.address}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          if (d.signalInfo != null)
                            Text(
                              d.signalInfo!,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class _CheckResultTile extends StatelessWidget {
  final CheckExecutionResult item;

  const _CheckResultTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final (Color badgeBg, Color badgeFg, IconData icon) = switch (item.status) {
      CheckExecutionStatus.completedNormal => (
          AppColors.surfaceContainer,
          AppColors.naturalTeal,
          Icons.check_circle_outline_rounded,
        ),
      CheckExecutionStatus.indicatorNoted => (
          AppColors.amberLight,
          AppColors.softAmber,
          Icons.warning_amber_rounded,
        ),
      CheckExecutionStatus.permissionDenied => (
          AppColors.coralLight,
          AppColors.mutedCoral,
          Icons.lock_outline_rounded,
        ),
      CheckExecutionStatus.unavailable ||
      CheckExecutionStatus.failed ||
      CheckExecutionStatus.skipped =>
        (
          AppColors.surfaceContainerHigh,
          AppColors.textSecondary,
          Icons.info_outline_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: badgeFg),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.deepForestGreen,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Text(
                  item.status.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.summary,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (item.limitationNote != null && item.limitationNote!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Note: ${item.limitationNote}',
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textTertiary,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
