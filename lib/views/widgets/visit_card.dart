import 'package:flutter/material.dart';

import '../../models/sync_status.dart';
import '../../models/visit_model.dart';
import 'shop_photo_preview.dart';
import 'sync_status_badge.dart';

class VisitCard extends StatelessWidget {
  const VisitCard({
    super.key,
    required this.visit,
    required this.syncing,
    required this.onRetry,
  });
  final Visit visit;
  final bool syncing;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final time = TimeOfDay.fromDateTime(visit.createdAt.toLocal())
        .format(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (visit.photoPath case final path?) ...[
                ShopPhotoPreview(path: path),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  visit.shopName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  time,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(visit.outcome, style: theme.textTheme.bodyLarge),
          if (visit.note != null) ...[
            const SizedBox(height: 4),
            Text(visit.note!, style: TextStyle(color: muted)),
          ],
          const SizedBox(height: 8),
          const Divider(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SyncStatusBadge(status: visit.status, syncing: syncing),
              ),
              if (!syncing && visit.status != SyncStatus.synced)
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
